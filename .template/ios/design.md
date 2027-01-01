# Design for every iPhone, and the iPhone Duo above all

From Apple's own pages, in our words. Each point links to the page it comes from, which says more.

The iPhone Duo is one app on two displays. Closed, the app has **compact** width, as on other iPhones in portrait. Open, it has
**regular** width. Build for those two, never for one screen.

## Checklist

**Size**

- [ ] The layout follows the size class, never the kind of device or its orientation. No design of its own for each way to hold
      it. ([Layout](https://developer.apple.com/design/human-interface-guidelines/layout#Size-classes),
      [tech talk](https://developer.apple.com/videos/play/tech-talks/111466/))
- [ ] No fixed widths and nothing measured from a screen, such as `UIScreen.main.bounds`: sizes come from the container.
      ([iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo#Best-practices),
      [Apple's answers](https://developer.apple.com/forums/thread/847644))
- [ ] Content stays inside the safe areas and margins, each side by itself: on the Duo the controls are along one side, so left
      and right differ. ([iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo#Vertical-controls))

**Open and closed**

- [ ] Open uses the extra room: a split view, two columns, or tabs as a sidebar. Not a stretched phone screen.
      ([tech talk, inner display](https://developer.apple.com/videos/play/tech-talks/111466/?time=454))
- [ ] Both have the same features in the same order of importance. Open may show one level more.
      ([iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo#Best-practices))
- [ ] Folding keeps the place, the scroll position and the typed text. To the app it is a change of size, not a restart, so keep
      what matters above the views that change. ([Apple's answers](https://developer.apple.com/forums/thread/847644))
- [ ] Nothing to tap or read lies in the fold when it's half open. Split views, sheets, alerts and menus move by themselves, and
      a view of your own asks for the reserved regions.
      ([iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo#Reserved-regions))

**Controls**

- [ ] Toolbars, tabs and Back are the system's own, so that the Duo can move them to its side.
      ([iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo#Vertical-controls))
- [ ] Each toolbar button has a symbol and a title. One with only text stays at the top, and the title is what the overflow menu
      shows. ([iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo#Vertical-controls))
- [ ] What you tap is 44 by 44 points, and never under 28 by 28.
      ([Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility#Mobility))

**Text**

- [ ] Text uses the system's styles, so it follows the size that people set.
      ([Typography](https://developer.apple.com/design/human-interface-guidelines/typography#Supporting-Dynamic-Type))
- [ ] In the largest size nothing is cut off or overlaps: rows grow, and what stood side by side stacks.
      ([Layout](https://developer.apple.com/design/human-interface-guidelines/layout#Adaptability))

**The build**

- [ ] Release builds come from Xcode 27.1 or later. With an older one the app doesn't fill the Duo's display.
      ([Apple's answers](https://developer.apple.com/forums/thread/847644))

## Look at it

Once, at the end of a feature, on a Mac:

```sh
.template/ios/pictures.sh
```

It takes eight pictures and says where they are: a small iPhone, a large one, and the Duo closed and open, each in the normal
text size and in the largest. Look at every one. It starts one simulator at a time, never beside somebody else's, and shuts it
down. The Duo needs Xcode 27.1 or later. Without it you get the other four, and the script says so and fails.

- **It only sees the first screen.** For another one, let the app open it when it gets an argument, and set `PICTURE_ARGS`
  ([settings](README.md#settings)).
- **The Duo folds while the app runs,** so a place or text that is lost shows. `simctl` can't fold: a small UI test in `Fold/`
  sets [the hinge](https://developer.apple.com/documentation/xcuiautomation/xcuihinge), and it isn't part of the app.
- **Half open,** and two apps side by side, are for you to try, in Device Hub, which comes with Xcode.

## An app that was there before this

Updates bring this page and the command, not the start screen, because the screens are the app's own. By hand:

1. Run `pictures.sh`, and go through the checklist with the pictures.
2. Where a list leads to a detail, use `NavigationSplitView` with a `selection`. It shows both when there is room and one when
   there isn't.
3. Move the selection and unsaved text into `@State` above the split view, or into the app's model.
4. Replace fixed widths, `UIScreen` and checks for the kind of device or its orientation.
5. If `Info.plist` has `UIRequiresFullScreen`, remove it once the app resizes well.
   ([Apple's note](https://developer.apple.com/documentation/technotes/tn3192-migrating-your-app-from-the-deprecated-uirequiresfullscreen-key))
