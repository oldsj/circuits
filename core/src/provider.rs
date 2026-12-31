//! Who answers a question: a provider with the family's own key, a server at home, or nobody but this app.

use std::fmt;
use std::net::IpAddr;
use std::time::Duration;

use genai::adapter::AdapterKind;
use genai::chat::{ChatMessage, ChatOptions, ChatRequest, ReasoningEffort, StopReason};
use genai::resolver::{AuthData, Endpoint};
use genai::{Client, ModelIden, ServiceTarget};

use crate::guard::whole_sentences;

/// Room for thinking and a short answer.
const MAX_TOKENS: u32 = 4_000;
const PATIENCE: Duration = Duration::from_secs(60);

/// Not Google: the Gemini API's terms rule out apps that people under 18 are likely to use.
#[derive(Clone, Copy, Debug, PartialEq, Eq, uniffi::Enum)]
pub enum Provider {
    /// Fixed sentences from this app, to try it out. Nothing is sent.
    Pretend,
    Anthropic,
    OpenAi,
    /// Any server that speaks like OpenAI's, such as Ollama at home.
    Own,
}

/// What a grown-up has set. The key isn't in it.
#[derive(Clone, Debug, PartialEq, Eq, uniffi::Record)]
pub struct Setup {
    pub is_on: bool,
    pub provider: Provider,
    pub model: String,
    /// Only for a server of one's own.
    pub address: String,
}

/// Never printed, whoever asks.
pub(crate) struct Key(pub String);

impl fmt::Debug for Key {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("Key(hidden)")
    }
}

/// Why there is no answer. It holds nothing of what was sent or came back, because errors get logged.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Trouble {
    Setup,
    Key,
    TooMany,
    Unreachable,
    Refused,
}

impl Trouble {
    pub fn text(self) -> &'static str {
        match self {
            Self::Setup => {
                "AI help isn’t set up right. A grown-up can check the key, the model and the address."
            }
            Self::Key => "The key doesn’t work. A grown-up can check it.",
            Self::TooMany => {
                "That’s too many questions at once, or the account is empty. Try again later."
            }
            Self::Unreachable => {
                "I can’t reach the AI help right now. Everything else works without it."
            }
            Self::Refused => "I can’t answer that one. A grown-up can help you with it.",
        }
    }
}

/// The address to ask at. Everything goes encrypted, except to a server at home.
#[uniffi::export]
pub fn is_good_address(address: &str) -> bool {
    base(address).is_some()
}

fn base(address: &str) -> Option<String> {
    let url = reqwest::Url::parse(address.trim()).ok()?;
    let host = url.host_str()?;
    let is_plain = match url.scheme() {
        "https" => false,
        "http" => true,
        _ => return None,
    };
    // A name and password in an address would end up in places a key never goes.
    if is_plain && !is_at_home(host) || !url.username().is_empty() || url.password().is_some() {
        return None;
    }
    let path = url.path().trim_end_matches('/');
    let path = if path.is_empty() { "/v1" } else { path };
    let port = url.port().map(|p| format!(":{p}")).unwrap_or_default();
    Some(format!("{}://{host}{port}{path}/", url.scheme()))
}

fn is_at_home(host: &str) -> bool {
    match host.trim_matches(['[', ']']).parse() {
        Ok(IpAddr::V4(ip)) => ip.is_private() || ip.is_loopback() || ip.is_link_local(),
        Ok(IpAddr::V6(ip)) => {
            ip.is_loopback() || ip.is_unique_local() || ip.is_unicast_link_local()
        }
        Err(_) => host == "localhost" || host.ends_with(".local"),
    }
}

pub(crate) async fn ask(
    setup: &Setup,
    key: &Key,
    rules: String,
    talk: Vec<ChatMessage>,
) -> Result<String, Trouble> {
    let (kind, base) = match setup.provider {
        Provider::Pretend => return Err(Trouble::Setup),
        Provider::Anthropic => (
            AdapterKind::Anthropic,
            "https://api.anthropic.com/v1/".to_owned(),
        ),
        Provider::OpenAi => (AdapterKind::OpenAI, "https://api.openai.com/v1/".to_owned()),
        Provider::Own => (
            AdapterKind::OpenAI,
            base(&setup.address).ok_or(Trouble::Setup)?,
        ),
    };
    let model = setup.model.trim();
    if model.is_empty() || (setup.provider != Provider::Own && key.0.is_empty()) {
        return Err(Trouble::Setup);
    }
    // A redirect could take the key and the question somewhere else.
    let web = reqwest::Client::builder()
        .redirect(reqwest::redirect::Policy::none())
        .timeout(PATIENCE)
        .build()
        .map_err(|_| Trouble::Setup)?;
    let client = Client::builder()
        .with_reqwest(web)
        .build()
        .map_err(|_| Trouble::Setup)?;
    let target = ServiceTarget {
        endpoint: Endpoint::from_owned(base),
        // Always one of ours, or the library would look for another.
        auth: AuthData::from_single(if key.0.is_empty() { "none" } else { &key.0 }),
        model: ModelIden::new(kind, model.to_owned()),
    };
    let mut options = ChatOptions::default().with_max_tokens(MAX_TOKENS);
    if setup.provider == Provider::Anthropic {
        options = options.with_reasoning_effort(ReasoningEffort::Low);
    }
    if setup.provider == Provider::OpenAi {
        // Some accounts save every answer unless told not to. The library ignores its own `store` here.
        options = options.with_extra_body(serde_json::json!({"store": false}));
    }
    let request = ChatRequest::new(talk).with_system(rules);
    // The library's errors can hold the whole question, so nothing but the number is taken from them.
    let reply = client
        .exec_chat(target, request, Some(&options))
        .await
        .map_err(|error| match error.status().map(|s| s.as_u16()) {
            Some(401 | 403) => Trouble::Key,
            Some(402 | 429) => Trouble::TooMany,
            Some(400 | 404 | 422) => Trouble::Setup,
            _ => Trouble::Unreachable,
        })?;
    if matches!(reply.stop_reason, Some(StopReason::ContentFilter(_))) {
        return Err(Trouble::Refused);
    }
    let text = reply.first_text().unwrap_or_default();
    Ok(match reply.stop_reason {
        // Cut off in the middle.
        Some(StopReason::MaxTokens(_)) => whole_sentences(text).unwrap_or_default(),
        _ => text.to_owned(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_a_server_at_home_may_be_asked_unencrypted() {
        for good in [
            "https://ai.example.test",
            "http://192.168.1.20:11434",
            "http://10.0.0.5:11434/v1/",
            "http://172.20.1.1",
            "http://mac.local:11434",
            "http://localhost:11434",
            "http://[fd00::1]:11434",
        ] {
            assert!(is_good_address(good), "{good}");
        }
        for bad in [
            "",
            "192.168.1.20:11434",
            "http://ai.example.test",
            "http://8.8.8.8",
            "http://172.32.0.1",
            "http://192.168.1.20.example.test",
            "http://mac.local.example.test",
            "http://[2001:db8::1]",
            "ftp://192.168.1.20",
            "https://user:secret@example.test",
        ] {
            assert!(!is_good_address(bad), "{bad}");
        }
        assert_eq!(
            base("http://10.0.0.5:11434").as_deref(),
            Some("http://10.0.0.5:11434/v1/")
        );
    }
}
