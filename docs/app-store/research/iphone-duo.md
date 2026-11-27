# iPhone Duo research (compiled 2026-11-27)

Scope: adapting a pure SwiftUI app (SwiftUI App lifecycle, deployment target iOS 18, Xcode 27.2 / iOS 27.2 SDK) for iPhone Duo.

## How to read the confidence labels

- **[SDK]** Read directly from the local iOS 27.2 simulator SDK headers / .swiftinterface files. Ground truth for names and availability.
- **[SIM]** Read directly from the local simulator device type (`/Library/Developer/CoreSimulator/Profiles/DeviceTypes/iPhone Duo.simdevicetype`) or from `simctl` output on this Mac.
- **[XCODE]** Read from files shipped inside Xcode 27.2 (the bundled `app-resizability` agent skill).
- **[APPLE-RAW]** Apple web page fetched as raw Markdown (text arrived unmodified): technology overview article, TN3192, Device Hub article, Xcode 27.1 release notes, `onHingeChange` and `ArrangementView` reference pages.
- **[APPLE-EXTRACT]** Apple web page (HIG, Tech Talk transcripts, forum threads, news post, App Store Connect help) read through a fetch tool that extracts/quotes with a small model. Quotes are as the tool returned them; treat wording as close but not letter-perfect.
- **[3P]** Third-party report.
- **[INFERRED]** My own derivation from the above. Not stated by Apple.
- **[NOT FOUND]** Looked for it, no source states it.

Not read: iOS 27.1 release notes (URL guessed, returned 404). Nothing was booted, built, or created.

---

## 0. Sources

Apple (web):
- Preparing your app for iPhone Duo (article): https://developer.apple.com/documentation/technologyoverviews/preparing-your-app-for-iphone-duo
- Three steps to make your app shine on iPhone Duo: https://developer.apple.com/iphone-duo/prepare/
- Get ready for iPhone Duo (hub): https://developer.apple.com/iphone-duo/
- HIG, Designing for iPhone Duo: https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo
- Tech Talk 111461, Prepare your app for iPhone Duo: https://developer.apple.com/videos/play/tech-talks/111461/
- Tech Talk 111462, Raise the bar with iPhone Duo: https://developer.apple.com/videos/play/tech-talks/111462/
- Tech Talk 111463, Strike a pose with adaptive layouts on iPhone Duo: https://developer.apple.com/videos/play/tech-talks/111463/
- Tech Talk 111464, Leverage multiple displays and scenes on iPhone Duo: https://developer.apple.com/videos/play/tech-talks/111464/
- Tech Talk 111466, Design for iPhone Duo: https://developer.apple.com/videos/play/tech-talks/111466/
- (Not read) Tech Talk 111465, Build a great camera experience for iPhone Duo
- Forum, A Summary of the iPhone Duo Group Lab (Apple DTS Engineer): https://developer.apple.com/forums/thread/847644
- Forum, iPhone Duo and the Safe-Area (DTS reply): https://developer.apple.com/forums/thread/848203
- Forum, Deterministic detection of inner vs outer display (Frameworks Engineer reply): https://developer.apple.com/forums/thread/847995
- TN3192, Migrating your app from the deprecated UIRequiresFullScreen key: https://developer.apple.com/documentation/technotes/tn3192-migrating-your-app-from-the-deprecated-uirequiresfullscreen-key
- Interacting with your app in Device Hub: https://developer.apple.com/documentation/xcode/interacting-with-your-app-in-device-hub
- Running your app on simulated or physical devices: https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices
- Xcode 27.1 Release Notes: https://developer.apple.com/documentation/xcode-release-notes/xcode-27_1-release-notes
- SwiftUI `onHingeChange(isEnabled:_:)`: https://developer.apple.com/documentation/swiftui/view/onhingechange(isenabled:_:)
- SwiftUI `ArrangementView`: https://developer.apple.com/documentation/swiftui/arrangementview
- News, Prepare and submit your apps for iPhone Duo (2026-10-05): https://developer.apple.com/news/?id=kkphp5qo
- App Store Connect screenshot specifications: https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications

Local:
- SDK: `/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs/iPhoneSimulator27.2.sdk`
  - `System/Library/Frameworks/UIKit.framework/Headers/` : `UIHinge.h`, `UIHingeInteraction.h`, `UIViewReservedRegion.h`, `UIViewLayoutRegion.h`, `UIArrangementViewController.h`, `UISplitArrangement.h`, `UIOverlayArrangement.h`, `UIVerticalBarEdge.h`, `UIViewController.h`, `UIView.h`, `UIWindowScene.h`, `UISheetPresentationController.h`, `UITabBarControllerSidebar.h`, `UINavigationItem.h`, `UIBarButtonItem.h`
  - `System/Library/Frameworks/SwiftUICore.framework/Modules/SwiftUICore.swiftmodule/arm64-apple-ios-simulator.swiftinterface`
  - `System/Library/Frameworks/SwiftUI.framework/Modules/SwiftUI.swiftmodule/arm64-apple-ios-simulator.swiftinterface`
  - `System/Library/Frameworks/UIKit.framework/Modules/UIKit.swiftmodule/arm64-apple-ios-simulator.swiftinterface`
- Simulator device type: `/Library/Developer/CoreSimulator/Profiles/DeviceTypes/iPhone Duo.simdevicetype/Contents/Resources/{profile,capabilities}.plist`
- Xcode bundled skill: `/Applications/Xcode.app/Contents/PlugIns/IDEIntelligenceChat.framework/Versions/A/Resources/app-resizability.idechatprompttemplate` and `app-resizability-ref-*.md.packaged`
- Device Hub app: `/Applications/Xcode.app/Contents/Applications/DeviceHub.app`
- No local documentation set (`Developer/Documentation` absent) and no Duo sample code found in the SDK.

Third party:
- MacRumors 2026-10-05: https://www.macrumors.com/2026/10/05/apple-opens-iphone-duo-app-submissions/

---

## 1. Display specs

### Confirmed numbers

| | Outer display (`primary`, screenID 1) | Inner display (`primary-1`, screenID 3) |
|---|---|---|
| Pixels [SIM] | 1398 x 2034 | 2007 x 2853 |
| Scale [SIM] | 3 | 3 |
| Points [INFERRED = px / 3] | 466 x 678 | 669 x 951 |
| Pixel density [SIM] | 460 ppi | 460 ppi |
| Diagonal [INFERRED from px and ppi] | about 5.4 in | about 7.6 in |
| Corner radii, points [SIM] | UL 8, LL 8, UR 59, LR 59 | 55 on all four |
| `nativeOrientation` / `nativeRotation` [SIM] | 0 / 0 | 270 / 270 |
| App Store screenshot sizes [APPLE-EXTRACT] | Portrait 1398 x 2034, Landscape 2034 x 1398 | Portrait 2007 x 2853, Landscape 2853 x 2007 |

Other device facts [SIM]: `modelIdentifier` iPhone19,4; `productClass` V68; `idiom` phone; `ArtworkDeviceSubType` 2034; `DeviceCornerRadius` 59; `DeviceSupportsDynamicIsland` true; `touch-id` true and `pearl-id` false (Touch ID, not Face ID); `HomeButtonType` 2; `IsLargeFormatPhone` true; `DeviceSupportsEnhancedMultitasking` false; `minRuntimeVersion` 27.1; a `resizable` scene display is declared behind feature `com.apple.CoreSimulator.display.resizableScene`.

The App Store screenshot pixel sizes match the simulator profile exactly, so the pixel sizes are confirmed by two independent Apple sources.

### Size classes

| Context | Horizontal | Vertical | Source |
|---|---|---|---|
| Outer, portrait (466 x 678 pt) | compact | regular | Tech Talk 111461 [APPLE-EXTRACT] |
| Outer, landscape (678 x 466 pt) | compact | compact | Tech Talk 111461 [APPLE-EXTRACT] |
| Inner, either orientation (951 x 669 or 669 x 951 pt) | regular | regular | Tech Talk 111461, Group Lab summary [APPLE-EXTRACT] |
| Inner, 50/50 Split View multitasking (about half the inner display) | [NOT FOUND] | [NOT FOUND] | Test it. Assume it can be compact width. |

Quotes [APPLE-EXTRACT]:
- "On the outer display, like other iPhone models, iPhone Duo has regular vertical size class and compact horizontal size class in portrait, and compact vertical and horizontal size classes in landscape."
- "On the inner display, the additional space lets you show more content like sidebars. As such, it has regular horizontal and vertical size classes."
- Group Lab: portrait-locked apps "on the inner display, it adapts and provides regular-regular size classes, ignoring orientation restrictions."
- HIG: "A compact width layout for the outer display and a regular width layout for the inner display give you the fundamentals for every pose."

### Orientation naming and which way the inner display opens [INFERRED]

Two outer-display halves side by side are about 932 x 678 pt, which matches the inner display's 951 x 669 pt landscape shape, and the inner panel's `nativeRotation` is 270. So opening the phone like a book (hinge vertical) puts the inner display in **landscape, 951 x 669 pt**, and rotating the open phone 90 degrees gives **portrait, 669 x 951 pt**. This agrees with HIG wording: "The controls remain on the side when the device opens in landscape to ensure a consistent experience as people move between displays." Verify in the simulator.

### Camera / Dynamic Island [APPLE-EXTRACT, qualitative only]

- Outer: "The outer front-facing camera is in the corner and is always visible, vertically aligned with controls on the side." It "expands into the Dynamic Island for Live Activities." The side strip holds, top to bottom: Dynamic Island, status bar, toolbar, tab bar (HIG diagram alt text). Design talk: controls "move to the right side of the display." The outer mask's rounded corners are on the right (UR/LR 59) and near-square on the left (8), so the hinge spine is the left edge of the closed device and the camera strip is on the right [SIM + INFERRED].
- Inner: "The inner camera is behind the display and stays hidden until the camera is active." It is an occlusion reserved region only while the camera is active. Exact position [NOT FOUND].
- Exact camera cutout coordinates on either display [NOT FOUND]. The simulator's `sensor_bar_class_04.pdf` and framebuffer masks contain no cutout geometry.

### Safe-area insets [NOT FOUND as numbers]

No Apple page read gives numeric safe-area insets. The only number seen is from a non-Apple developer in forum thread 847995: an "82 pt top status band" on the inner display (unverified, single observation). Measure in the simulator rather than hard-coding anything. Structure of the insets is covered in section 3.

### Crease / hinge location

- "A hinge in the center" (HIG). When partially open "the folding region divides the inner display into multiple usable regions, excluding the region at the center as the display folds." [APPLE-EXTRACT]
- The fold is a **division reserved region**. "On iPhone Duo, the fold's division region is only active when someone has folded the device. When flat, it's inactive and has a width of zero." (Tech Talk 111463) [APPLE-EXTRACT]
- Width of the active folding region in points [NOT FOUND]. Read it at runtime from `ReservedRegion.frame`.
- [INFERRED] In inner landscape the fold is a vertical band at about x = 475 pt; in inner portrait it is a horizontal band at about y = 475 pt.

---

## 2. Postures and what the app sees

Apple's names: closed, open (fully open), partially folded / partially open. HIG shows six poses; the technology overview lists "closed, folded like a tent, open in a wide layout, partially folded, open in a tall layout, and folded like a laptop." [APPLE-RAW]

| Posture | Lit display | Scene size (pt) | Size classes | Hinge status [SDK] | Fold region |
|---|---|---|---|---|---|
| Closed | Outer | 466 x 678 / 678 x 466 | wC hR / wC hC | `.closed` | none on this display |
| Fully open | Inner | 951 x 669 / 669 x 951 | wR hR | `.fullyOpen` | division region inactive, width 0 |
| Partially open (book, laptop/tabletop) | Inner | same as open | wR hR | `.partiallyOpen` plus `angle` | division region active |
| Tent (stood on its edges, outer display facing) | Outer per Tech Talk 111461 ("set the phone down like a tent" in outer landscape) | outer landscape | wC hC | [NOT FOUND] | n/a |

Which display is lit at intermediate angles is system policy. I found no Apple statement of the angle threshold.

### Same scene or a new one?

Same scene. Group Lab summary (Apple DTS) [APPLE-EXTRACT]:
- "Treat display transitions as size-class and trait changes, not a scene disconnect or app termination; your process stays alive."
- "...the app undergoes a dynamic resizing and transitions from the inner display to the compact outer display, maintaining the existing scene and application state."
- "...hinge angle resizing is just a trait/geometry change to the existing scene."
- "iPhone Duo honors UIRequiresFullScreen and apps adapt in place as the device opens and closes rather than backgrounding."
- Folding while typing: "the active editing session and keyboard do not get a completely new scene."

Mechanics [SDK + APPLE-RAW]:
- The `UIWindowScene` moves between `UIScreen`s. `UIWindowSceneDelegate.windowScene(_:didUpdateEffectiveGeometry:)` (iOS 26+) is "Always called when a `UIWindowScene` moves between screens." Compare `effectiveGeometry.coordinateSpace.bounds` (TN3192).
- `UIWindowScene.displayLink(target:selector:)` (iOS 27.0) is "automatically retargeted when the scene moves between displays."
- In SwiftUI this arrives as a normal size change plus `horizontalSizeClass` / `verticalSizeClass` environment changes. No scene phase change is documented for a fold.
- `UIScreen.main` is ambiguous on a two-display device and "will be deprecated in a future release." Use `view.window?.windowScene?.screen`, `traitCollection.displayScale`, `@Environment(\.displayScale)`.
- "There is intentionally no API" to tell inner from outer display (Apple Frameworks Engineer, thread 847995).

### Continuity expectation

- HIG: "An app designed for iPhone Duo adapts seamlessly to both displays, providing a continuous experience as the device opens and closes." "Keep functionality and the state of elements the same between displays." "Avoid extreme layout changes as people fold the device." "Don't reinvent your app when it resizes."
- Group Lab summary: process state, text input, scroll position and video playback generally persist because it is the same scene. For scenes that really disconnect: "implement stateRestorationActivity(for:) to save an NSUserActivity." (SwiftUI equivalents: `@SceneStorage`, `NSUserActivity` handlers. [INFERRED mapping])
- `UserDefaults` / `@AppStorage` are app-wide, not per window.

### Multitasking and multiple windows [APPLE-EXTRACT, Tech Talk 111464]

- "All apps participate in multitasking on iPhone Duo, where two apps can be placed in a side-by-side layout." (50/50 Split View on the inner display. There is also a stacked video-plus-app layout.)
- "iPhone Duo is the first iPhone to support multiple instances of your app's UI. If your app supports this on iPad, it will on iPhone Duo as well." New windows cannot be created on the outer display. "Make sure you handle errors when requesting new scenes."

---

## 3. Hinge, reserved regions, safe areas

### Does the system add a safe-area inset for the crease?

No evidence of a hinge safe-area inset or a hinge layout guide. The fold is exposed through the new **reserved regions** API, and system containers adapt automatically. Group Lab: "Size classes alone aren't enough for division-aware layout." "Insets alone may not be enough."

What adapts automatically [APPLE-EXTRACT]:
- "Components like alerts, context menus, and sheets automatically move to account for the fold, while larger components like split views adapt their columns' width and margins to match the symmetry of the inner display."
- "sheets slide over to avoid resting in the fold." Alerts move to the trailing side when folded like a book.
- Split views go to an even 50/50 when partially folded (Notes, Reminders examples).
- "Scrollable content doesn't need to avoid this region." "Continuous scrolling content like articles, feeds, documents, and lists don't displace."
- "We found buttons are tough to tap when they land right in the fold."

### Reserved regions API

SwiftUI [SDK, `SwiftUICore`]:
```swift
@available(anyAppleOS 27.1, *)
public struct ReservedRegion : Equatable, Hashable, Identifiable, Sendable {
  public var id: ReservedRegion.ID { get }
  public var kind: ReservedRegion.Kind { get }      // .occlusion, .division
  public var frame: CGRect { get }
  public var margins: EdgeInsets { get }
  public var isActive: Bool { get }
}
// ReservedRegion.QueryOptions : OptionSet { static var includeInactive }

// on GeometryProxy
@available(anyAppleOS 27.1, *)
public func reservedRegions(kind: ReservedRegion.Kind,
                            options: ReservedRegion.QueryOptions = [],
                            layoutDirectionBehavior: LayoutDirectionBehavior = .mirrors) -> [ReservedRegion]
```

UIKit [SDK, `UIViewReservedRegion.h`, `UIView.h`], all `API_AVAILABLE(ios(27.1), tvos(27.1), visionos(27.1))`:
- `UIViewReservedRegion` (Swift `UIView.ReservedRegion`): `identifier`, `kind`, `frame` ("The rect of the region in the view's coordinate space, including the margins."), `margins` ("The margins included in the frame around the reserved rect for interactive content."), `isActive`.
- `UIViewReservedRegionKind`: `occlusionRegionKind` ("A region that is occluded by an element."), `divisionRegionKind` ("A region where an element should divide into two separate regions.").
- `UIViewReservedRegionQueryOptionsIncludeInactive`.
- `-[UIView reservedRegionsOfKind:]`, `-[UIView reservedRegionsOfKind:options:]`; Swift: `view.reservedRegions(kind:options:)`.

Usage shown by Apple (Tech Talk 111463):
```swift
GeometryReader { proxy in
  let regions = proxy.reservedRegions(kind: .division, options: .includeInactive)
  let frames = regions.map(\.frame)
}
```
Inactive regions are still useful for stable decisions: "in grid-like layouts, you could prefer even numbers of columns when a division region is present regardless of its active state."

### Hinge state API (input, not layout)

SwiftUI **does** expose the hinge. No `UIViewRepresentable` wrapper is needed on iOS 27.1+.

[SDK, `SwiftUICore`]:
```swift
@available(anyAppleOS 27.1, *)
public struct DeviceHinge : Hashable, Sendable {
  public var status: DeviceHinge.Status     // .closed, .partiallyOpen, .fullyOpen
  public var angle: Angle
}
@available(anyAppleOS 27.1, *)
public struct DeviceHingeContext : Equatable, Sendable {
  public var hinge: DeviceHinge?            // nil when no hinge is available
}
@available(anyAppleOS 27.1, *)
extension View {
  nonisolated public func onHingeChange(isEnabled: Bool = true,
      _ action: @escaping (_ oldContext: DeviceHingeContext, _ newContext: DeviceHingeContext) -> Void) -> some View
}
```
There is no hinge `EnvironmentValues` key in the interface; it is the modifier only. Note the SwiftUI `Status` has no `unknown` case, unlike UIKit.

[SDK, `UIHinge.h`, `UIHingeInteraction.h`], `API_AVAILABLE(ios(27.1), tvos(27.1), visionos(27.1))`:
- `UIHinge.Status`: `.unknown = 0`, `.closed = 1`, `.partiallyOpen = 2`, `.fullyOpen = 3`.
- `UIHinge`: `status`, `angle` (CGFloat, radians). "The rate and granularity of angle updates are system policy... If you only need to know whether the hinge is closed, partially open, or fully open, prefer `status` over the angle."
- `UIHingeInteraction(updateHandler:)`, `isEnabled`; `UIHingeInteraction.Update.hinge` is nil "when the interaction leaves a hierarchy that provides hinge updates."

Apple's rule [APPLE-RAW, `onHingeChange` reference]: "Don't use hinge updates for layout. To adapt your layout to the fold, use ArrangementView or ReservedRegion instead. Reserved region updates arrive during a layout pass, which might be animated." Hinge updates are for "driving an animation that responds to granular hinge angle changes, controlling a game, or showing the current angle."

### Arrangement views (the two-pane split at the hinge)

[SDK, `SwiftUICore`], all `@available(anyAppleOS 27.1, *)`:
```swift
public struct ArrangementView<Primary: View, Secondary: View> : View {
  public init(@ContentBuilder primary: () -> Primary, @ContentBuilder secondary: () -> Secondary)
}
extension View { func arrangementViewStyle(_ style: some ArrangementViewStyle) -> some View }
// styles: .automatic, .split, .overlay ; SplitArrangementViewStyle.axes(_:), OverlayArrangementViewStyle.axes(_:)
extension View {
  func splitArrangementLayoutRatio(_ ratio: CGFloat?) -> some View
  func splitArrangementLayoutRatio(minHorizontal:idealHorizontal:maxHorizontal:minVertical:idealVertical:maxVertical:) -> some View
  func splitArrangementLayoutSize(minWidth:idealWidth:maxWidth:minHeight:idealHeight:maxHeight:) -> some View
  func splitArrangementFixedLayoutSize(horizontal: Bool = true, vertical: Bool = true) -> some View
  func overlayArrangementEdge(_ edge: VerticalEdge?) -> some View
  func overlayArrangementEdge(_ edge: HorizontalEdge?) -> some View
}
extension EnvironmentValues {
  var splitArrangementAxis: Axis? { get set }
  var overlayArrangementZIndex: Int { get set }
}
```
UIKit [SDK]: `UIArrangementViewController` (`setViewController(_:for:animated:)`, `updateArrangement(_:animated:)`, `state(for:)`), `UISplitArrangement` (`.split`, `axes`, `ViewProperties` with `width`/`height` `DimensionRange` and `layoutPriority`; `Dimension.automatic/.intrinsic/.fractional(_:)/.absolute(_:)`), `UIOverlayArrangement` (`.overlay`), `UIArrangementViewState` (`zIndex`, `splitAxis`, `isHidden`), `UIViewController.arrangementViewController`. All iOS 27.1.

Behavior [APPLE-RAW, ArrangementView reference and technology overview]:
- Split: "next to each other horizontally when someone is holding the device in landscape orientation, or stacked vertically when someone is holding the device in portrait orientation." Primary is leading (landscape) or top (portrait). "When someone is holding a closed iPhone Duo in landscape orientation, the split arrangement only shows the primary view."
- Tech Talk 111463: "If the split arrangement cannot split among an axis, and it's the primary axis, the arrangement view chooses to only show a single view." Inputs are "the horizontal and vertical size class of the view, the aspect ratio of the view's width over its height, and whether there are any active division regions."
- `.arrangementViewStyle(.split.axes(.horizontal))` shows only the primary view in a vertical layout and both side by side in a horizontal layout.
- Overlay: primary floats over secondary when flat; when folded, secondary goes leading/top and primary trailing/bottom.
- Restrictions: "avoid adding an arrangement view inside another container such as a scroll view, navigation split view, grid... Also avoid placing some container views inside an arrangement view, such as a navigation split view or tab view." HIG: "Keep navigation outside of arrangement views."
- Apple's example nests `ArrangementView` directly inside a `NavigationStack`.

### Are safe areas asymmetric? Yes.

- Tech Talk 111461: "Keep in mind that safe areas are often asymmetric. This is especially true on iPhone Duo. For example, vertical buttons can appear on the left side in landscape and Split View multitasking. As such, avoid assuming that insets on opposite sides are equal."
- Xcode skill [XCODE]: "Asymmetric horizontal insets are the normal case. Where a vertical bar is present, one horizontal edge usually carries the whole inset and the other carries zero. Which edge carries it changes with the orientation and with the display in use." "An inset can hold a leading or trailing edge for the life of the scene... It is not a landscape condition, and it is not a sensor housing." "A sheet carries its own inset for a vertical bar." "A bare `ignoresSafeArea()` extends content under every edge, including one that holds a vertical bar."
- Vertical bars "stay on the same side in right-to-left languages" because they are hardware-aligned (HIG).
- Per-pose summary from the Group Lab thread: closed = bars along the trailing edge; open portrait = top and bottom insets; open landscape and Split View = leading or trailing insets, handle independently; partially folded = folding region is a division reserved region.

Detecting the vertical bar edge:
- SwiftUI [SDK]: `@available(anyAppleOS 27.1, *) EnvironmentValues.toolbarVerticalEdge: HorizontalEdge? { get }` (nil where the system never places a bar).
- UIKit [SDK]: `UITraitCollection.verticalBarEdge` (`UIVerticalBarEdge`: `.unspecified`, `.leading`, `.trailing`), `UITraitCollection.systemTraitsAffectingVerticalBarEdge`. iOS 27.1.

New bar layout regions [SDK, `UIViewLayoutRegion.h`]: `+layoutRegionForBarOnEdge:extent:` and `+layoutRegionForBarOnDirectionalEdge:extent:` (iOS 27.1); extent-less variants (iOS 27.2). Used with `UIView.layoutGuide(for:)` / `edgeInsets(for:)` (iOS 26).

### What apps should do

- Use system containers first (split views, tab views, navigation stacks, arrangement views).
- Do not place tappable controls in the fold. Scrolling content may cross it.
- "In a grid-style layout, prefer an even number of columns so content divides cleanly." (HIG)
- "Move only what's necessary to keep elements visible and easy to tap."
- For full-width content on the outer display, inset only around the reported occlusion region rather than a whole edge (DTS, thread 848203).

---

## 4. Orientation, UIRequiresFullScreen, letterboxing

### By SDK the app is built with [APPLE-EXTRACT, /iphone-duo/prepare/ and Tech Talk 111461]

- **iOS 26 SDK or earlier**: runs in a compatibility presentation. Closed: content sits to the left of the status bar and camera. Open: "your app will be a familiar size and aspect ratio", centered with empty space around it. Group Lab: "the app appears with the aspect ratio of an iPhone mini, complete with a letterbox where the vertical bar resides. On the inner display, the system centers that same aspect ratio on the screen." MacRumors [3P]: "Unoptimized apps show black borders."
- **iOS 27.0 SDK**: fills most of the inner display but still avoids the status bar strip.
- **iOS 27.1 SDK or later**: "Extends edge to edge on both displays, with toolbars and tab bars moving vertically below the status bar." This is the project's case (iOS 27.2 SDK).

So letterboxing / black bars are a consequence of the **SDK version**, not of being portrait-only.

### Orientation

- Outer display: "The interface orientation on the outer display behaves like any other iPhone."
- Inner display: "The inner display doesn't honor your supported interface orientations. As with Idiom, avoid checking interface orientation for layout decisions. Use size classes instead."
- Portrait-only apps (Group Lab): "Partially. The exact behavior depends on the display." They still get size class changes, and "on the inner display, it adapts and provides regular-regular size classes, ignoring orientation restrictions."
- Portrait upside down: same answer, the inner display does not honor supported orientations.
- **Unresolved contradiction in Apple's own material**: Tech Talk 111461 also says "iPhone Duo respects your supported interface orientations, but your app will scale on the inner display, including in Split View multitasking," in the sentence right after the UIRequiresFullScreen statement. The Group Lab thread likewise says both "honors UISupportedInterfaceOrientations" and "doesn't honor." My reading [INFERRED]: the "respects... but will scale" sentence describes apps that keep `UIRequiresFullScreen`; fully adaptive apps get all orientations on the inner display. Verify on the simulator with a portrait-only build.
- "If your app supports multitasking, the system requires it to support all orientations." (Group Lab)
- [SDK] New in iOS 27.0: `UIWindowSceneDelegate.supportedInterfaceOrientations(for windowScene:)`, which "replaces the app's UISupportedInterfaceOrientations Info.plist value for this scene."

### UIRequiresFullScreen

- Tech Talk 111461: "iPhone Duo will continue to honor the UIRequiresFullScreen key, but your app will still resize when someone opens or closes their iPhone Duo."
- TN3192 [APPLE-RAW]: "Prior to iOS 27, this key-value pair configures iPadOS apps only, and is ignored for iOS apps." "Starting in iOS 27 and iPadOS 27, `UIRequiresFullScreen` no longer opts your app out of resizing on either platform. Instead, the system resizes your app's scene discretely. This behavior applies when you build your app with the iOS 27 SDK or later and set `UIRequiresFullScreen` to `YES`, unless `UIRequiresFullScreenIgnoredStartingWithVersion` specifies version 27 or earlier." Discrete resize: the scene does not change size during the drag; afterwards "the scene moves to a `UIScreen` of exactly the same size."
- Xcode skill [XCODE]: "The target sets `UIRequiresFullScreen`. iOS 27 ignores it and resizes the scene anyway."
- Group Lab: "As soon as possible, you should remove UIRequiresFullScreen and adopt size-class-driven resizing."

### Info.plist needed to be treated as fully adaptive

No Duo-specific Info.plist key exists in anything I read. "apps don't need to require specific device capabilities." The requirements are:
1. Build with the iOS 27.1 SDK or later (Xcode 27.1+).
2. Do not set `UIRequiresFullScreen` (or set `UIRequiresFullScreenIgnoredStartingWithVersion` if it must stay for old OS versions).
3. Provide a launch screen (`UILaunchScreen` / `UILaunchStoryboardName` / `INFOPLIST_KEY_UILaunchScreen_Generation`). Required for App Store upload on iOS 27 (`ITMS-90870`, TN3208).
4. Scene-based lifecycle (automatic for SwiftUI App lifecycle).
5. Support all interface orientations (TN3192 lists this as a condition for resizable scenes; the Xcode skill only enforces it for the iPad declaration and calls a portrait-only iPhone declaration "normal").

Project check (read-only, `A Seat Awaits.xcodeproj/project.pbxproj`): no `UIRequiresFullScreen`; `INFOPLIST_KEY_UILaunchScreen_Generation = YES`; `INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES`; iPhone orientations are Portrait + LandscapeLeft + LandscapeRight; iPad has all four; `TARGETED_DEVICE_FAMILY = "1,2"`; no `UIScreen.main` or `UIDevice` orientation/idiom usage found in Swift sources. `Theme/AdaptiveLayout.swift` has an `isRegularWidth` helper based on `horizontalSizeClass`. The project already meets items 1 to 4.

---

## 5. System components on the inner display

### Bars (new "vertical bar" behavior)

- Outer display (closed): navigation bar, toolbar and tab bar merge into one vertical strip on the side (right edge per the design talk), under the Dynamic Island and status bar.
- Inner display, landscape: bars stay vertical on the side.
- Inner display, portrait: "The exception is the inner display in portrait, which has enough vertical space to keep standard horizontal bars."
- Split View multitasking: "each one places controls along its outer edge, so the left app has controls on the left."
- Only bars owned by navigation containers participate. In SwiftUI use `.toolbar` inside `NavigationStack` / `NavigationSplitView` and `TabView`. Custom bars do not move.
- Items need an icon to go vertical; text-only items and custom views stay horizontal. Always provide a title too (used in overflow).
- Overflow is bottom to top by default.

SwiftUI APIs [SDK]:
- `View.toolbarVerticalBehavior(_: ToolbarVerticalBehavior)` with `.automatic`, `.disabled` (27.1)
- `View.toolbarVerticalCompressionBehavior(_:)` with `.automatic`, `.prefersToolbarItems` (27.1)
- `ToolbarContent.axisBehavior(_: ToolbarItemAxisBehavior)` with `.automatic`, `.horizontalOnly`, `.verticalPreferred` (27.1)
- `ToolbarContent.visibilityPriority(_: ToolbarItemVisibilityPriority)` (iOS 27.0)
- `ToolbarOverflowMenu { }` (iOS 27.0)
- `ToolbarItemPlacement.topBarPinnedTrailing` (iOS 27.0)
- `EnvironmentValues.toolbarVerticalEdge` (27.1)
- `View.backgroundExtensionEffect()` to extend hero imagery under a vertical bar (iOS 26)

UIKit [SDK]: `UIViewController.preferredVerticalBarBehavior` (`UIVerticalBarBehavior.automatic/.disabled`), `childForPreferredVerticalBarBehavior`, `setNeedsUpdateOfVerticalBarConfiguration()` (27.1); `UIBarButtonItem.axisBehavior` (27.1), `.visibilityPriority` (27.0); `UINavigationItem.verticalBarCompressionBehavior` (27.1), `.additionalOverflowItems`, `.pinnedTrailingGroup` (16.0).

### Tab bars

- "By default, tabs will appear on the inner and outer display, laying out vertically when appropriate."
- Not an iPad-style top tab bar by default. Group Lab: "iOS displays a bottom tab bar rather than adapting into a sidebar the way iPadOS does."
- Sidebar is opt-in on the inner display: "For SwiftUI, set the default tab bar placement to sidebar. For UIKit, set the preferred placement to sidebar." "It works best for information-dense apps." (Health example)
- [SDK] SwiftUI: `@available(anyAppleOS 27.0, *) View.defaultTabBarPlacement(_ defaultPlacement: AdaptableTabBarPlacement)` with `.automatic`, `.tabBar`, `.sidebar`. (The older `defaultAdaptableTabBarPlacement(_:)` is iOS 18.) `EnvironmentValues.tabBarPlacement` reports the result.
- [SDK] UIKit: `UITabBarController.Sidebar.preferredPlacement` (`.automatic`, `.sidebar`, `.tabBar`), `isAvailable`, delegate `tabBarController(_:sidebarAvailabilityDidChange:)` (iOS 27.0). Header: "On iOS, this resolves to showing the tab bar by default."
- Tab items need both title and icon to appear vertically.

### NavigationSplitView

- "Fully adaptive." Closed: "columns will collapse to single-stack navigation. When open, columns will appear both tiled and as overlays."
- Columns go 50/50 when partially folded and adjust "width and margins to match the symmetry of the inner display."
- Bars: "In a split view displaying multiple views, the system shows bars horizontally for the sidebar or content view, and vertically for the detail view." Only the detail column gets the vertical bar.
- Inspectors: `.inspector(isPresented:content:)` is a trailing column in regular width, a sheet in compact width / outer display; it does not get its own vertical bar.

### Sheets

- Outer display: sheet toolbars are vertical by default; opt out with `toolbarVerticalBehavior(.disabled)` (suggested for sheets with a single button such as Close).
- Inner display: "sheets are centered." "in both landscape and portrait, sheets use standard horizontal bars" unless placed trailing.
- Partially folded: "sheets slide over to avoid resting in the fold."
- Placement [SDK]: SwiftUI `@available(anyAppleOS 27.0, *) View.presentationPlacement(_: PresentationPlacement)` with `.automatic`, `.leading`, `.center`, `.trailing`; UIKit `UISheetPresentationController.preferredPlacement` (iOS 27.0, ignored when `sourceView` is set). Leading sheets keep horizontal bars; trailing sheets get a vertical bar.
- Exact sheet width, form vs page sizing, and detent behavior on the inner display [NOT FOUND]. Existing `prefersPageSizing` (iOS 17, default NO on iOS 18+) and detents are unchanged in the headers. Test `presentationDetents` on the inner display.

### Popovers, menus, alerts

- "Other presentations like popovers, context menus, and alerts also adapt to each pose."
- "Action sheets, alerts, menus, and popovers... can appear over a reserved region... The system automatically repositions components around the reserved region."
- Popovers stay popovers only in regular width; compact width uses the adaptive presentation style (existing behavior).

### Keyboard [mostly NOT FOUND]

- No Apple source read says the inner-display keyboard is split or floating.
- Group Lab: use the standard keyboard notifications; folding while typing keeps the editing session.
- Tech Talk 111462: keyboard accessory bars "should remain attached to keyboard rather than moving to the vertical axis." The keyboard reduces vertical space, causing more toolbar overflow.
- Tech Talk 111463: a focused search field sits over the keyboard and "as the device folds, its width and position adapt."
- Keyboard layout when partially folded [NOT FOUND]. Test text entry in every pose.

### horizontalSizeClass on the inner display

Regular in both orientations (see section 1). Unknown for half-width Split View multitasking.

---

## 6. Do's, don'ts, App Store and review

### Do

- Build with Xcode 27.1+ / iOS 27.1+ SDK.
- Drive layout from size classes and container size. "focus on two size classes: compact width on the outer display and regular width on the inner display."
- Use layout margins and safe-area insets, each edge independently.
- Keep the same functionality, hierarchy and element state in every pose. Show an extra level of hierarchy on the inner display (Mail: list or message when closed, both when open).
- Use system containers and system bars. Give toolbar and tab items both a symbol and a title. Group related toolbar items.
- Keep controls near the content they affect (leading pane controls stay above the leading pane).
- Use reserved regions for custom controls near the fold or camera.
- Test in every pose and rotation, and in Split View multitasking on both sides.

### Don't

- Don't use `UIScreen.main`, `UIDevice.current.orientation`, interface orientation, or `userInterfaceIdiom` for layout.
- "don't treat `horizontalSizeClass == .regular` as iPad"; remove checks for specific device heights.
- Don't hard-code widths, breakpoints, or screen metrics.
- Don't design a separate layout per pose or tie features to a pose.
- Don't place interactive elements in the fold. Don't displace continuously scrolling content.
- Don't override the default bar placement in general. Don't build custom bars.
- Don't use hinge updates for layout.
- Don't override `horizontalSizeClass` (it "would very likely interfere").
- Don't try to detect inner vs outer display.
- Check full-bleed media using `.aspectRatio(contentMode: .fill)`, since wide displays can crop key content.

### App Store / App Review

- Duo optimization is **not required** to ship. "iOS apps run on iPhone Duo even without adopting the iOS 27 SDK." Existing apps run automatically. No App Review rule about Duo was found in anything read; the news post "doesn't say anything specific about App Review."
- **Screenshots**: App Store Connect has an iPhone Duo slot. Outer 1398 x 2034 (portrait) / 2034 x 1398 (landscape); inner 2007 x 2853 (portrait) / 2853 x 2007 (landscape).
- **Badge**: "When you submit iPhone Duo screenshots in App Store Connect, your App Store product page will display a badge to let people know your app is made for iPhone Duo."
- **Upcoming requirement**: screenshot spec page: "Starting in April 2027, screenshots will be required for any app using the iOS 27.1 SDK or later." News post (as extracted): "Starting April 2027, any submitted apps or games must include iPhone Duo screenshots." The two wordings differ in scope; the spec page ties it to the iOS 27.1 SDK. Since this project builds with the 27.2 SDK, plan on Duo screenshots by April 2027.
- App Store Connect has a preview tool for Duo assets, and featuring nominations can state the app is "optimized for iPhone Duo across all device poses."
- Related iOS 27 submission rule: a launch screen is required (`ITMS-90870`). Already satisfied by this project.
- Device availability date: 2026-10-23 (news post, MacRumors).

---

## 7. Simulator testing

- Minimum: Xcode 27.1 and an iOS 27.1+ simulator runtime. [SIM] `profile.plist` `minRuntimeVersion` = 27.1.
- This Mac [SIM]: device type `iPhone Duo (com.apple.CoreSimulator.SimDeviceType.iPhone-Duo)` is installed; runtime `iOS 27.2 (24B8117)` is installed and Ready (also 18.6, 26.5, 27.0 beta). No iPhone Duo simulator device exists yet under iOS 27.2 (`simctl list devices` shows an empty iOS 27.2 section). One must be created in Device Hub or with `xcrun simctl create "iPhone Duo" com.apple.CoreSimulator.SimDeviceType.iPhone-Duo com.apple.CoreSimulator.SimRuntime.iOS-27-2` (not run).
- Simulators now run inside **Device Hub** (`/Applications/Xcode.app/Contents/Applications/DeviceHub.app`).
- Switching poses [APPLE-RAW, Interacting with your app in Device Hub]:
  - "To close the iPhone Duo, click the Closed button on the right of the Rotate Right button."
  - "To partially open the iPhone Duo, click the Partially Open button in the middle of the three device pose buttons."
  - "To fully open the iPhone Duo, click the Open button on the far right."
  - "To fold the device to any angle, hold the Option key while dragging the slider that appears below the bezel."
  - Rotation: rotate button under the bezel, or Controls > Rotate Left / Rotate Right, or Device > Orientation.
  - No menu item or keyboard shortcut for poses is documented.
- Split View test: "Drag your app using the home indicator at the bottom to one side of the screen," then the other side.
- **simctl**: `xcrun simctl help` in Xcode 27.2 lists no posture / hinge / fold subcommand, and `simctl ui` only has `appearance`, `increase_contrast`, `content_size`. `simctl io <device> enumerate` and `--display` can target the two screens (`primary`, `primary-1`) for screenshots and recording; `simctl io ... screenConfig power|geometry` exists but is not documented as a pose control. Posture is a Device Hub control only, as far as documented. (This Claude session's iOS Simulator tool also advertises a `set_posture` action with `closed` / `half_open` / `open` and an angle; that is session tooling, not an Apple CLI.)
- Other test surfaces: the resizable iPhone simulator in Device Hub and iPhone Mirroring resizing on macOS 27 ("a reasonable approximation"). "the iPhone Duo simulator in Xcode 27.1... best represents the full native experience."
- Xcode Previews: "The canvas overrides picker now includes a Display group for previewing content on a device's alternative display."
- Known issues (Xcode 27.1 release notes): first simulator launch can take several minutes; StandBy unavailable; "Running and debugging most app extensions is unavailable in the iPhone Duo Simulator runtime"; `CameraCaptureAccessory` can use both displays without a capture session in the simulator; iOS 27.1-only APIs fail to compile for Mac Catalyst (guard with `#if !targetEnvironment(macCatalyst)`).
- Xcode's bundled agent skill `app-resizability` targets Duo readiness (`xcrun agent skills export` exports it). It is UIKit-centric: `UIScreen.main`, orientation, idiom, scene lifecycle, safe areas.

---

## 8. Implementation checklist: SwiftUI seating-chart editor

Goal: guest list beside the floor plan on the inner display, tabs on the outer display, no loss of in-progress state when folding.

1. **Branch on size class, not device.** `horizontalSizeClass == .regular` means side by side; compact means the existing tab / single-pane flow. Never check idiom, screen size, or hinge status for this. The inner display is regular/regular in both orientations; the outer is compact width in both. Also handle compact width while on the inner display (Split View multitasking).
2. **Hoist all editor state above the branch.** Folding keeps the same scene and process, but an `if regular { TwoPane } else { Tabs }` swap destroys `@State` owned by the swapped subtree. Keep selection, canvas zoom / pan, the item being dragged, undo stack, search text, scroll target and unsaved edits in an `@Observable` model (the existing store) or in `@State` owned by a parent that survives the swap. Give panes stable identity.
3. **Pick the two-pane container.**
   - Option A, iOS 27.1+: `ArrangementView { FloorPlan() } secondary: { GuestList() }.arrangementViewStyle(.split.axes(.horizontal))` inside a `NavigationStack`. It shows only the primary when it cannot split horizontally, goes 50/50 around the fold when partially open, and needs no hinge code. Tune with `splitArrangementLayoutRatio` / `splitArrangementLayoutSize`. Requires `if #available(iOS 27.1, *)` with a fallback, since the deployment target is iOS 18. Do not nest it in `NavigationSplitView`, `ScrollView`, `List`, or put `TabView` inside it.
   - Option B, all OS versions: `NavigationSplitView` (guest list as sidebar or content, floor plan as detail). Collapses to a stack when closed, tiles when open, evens out at the fold automatically, and gets correct bar placement (only the detail column's bar goes vertical).
   - Decide how compact width maps to tabs: the same model must back both, and the selected guest / table must carry over.
4. **Keep the same features in both presentations.** Anything reachable in the two-pane layout must be reachable in the tab layout, and the reverse.
5. **Bars.** Keep toolbars in `.toolbar` on `NavigationStack` / `NavigationSplitView` and tabs in `TabView` so they move to the vertical strip. Give every toolbar item a symbol and a title. Use `visibilityPriority(.high)` for the most used editor actions, `ToolbarOverflowMenu` for the rest, `.topBarPinnedTrailing` for Done, `.cancellationAction` for Close. On the editor tab consider `.toolbarVerticalCompressionBehavior(.prefersToolbarItems)` so editing tools win over tabs. Availability-gate the 27.x modifiers.
6. **Custom canvas chrome.** The floor plan's own floating controls (zoom, palette, assign-mode banner) are custom views, so they will not move automatically. Keep them inside the safe area, read each edge independently, and never assume left equals right. Use `@Environment(\.toolbarVerticalEdge)` (27.1) if a control must sit opposite the vertical bar. Let only the canvas background `ignoresSafeArea()`.
7. **Fold avoidance for custom controls.** The canvas itself may span the fold (scrollable / pannable content is exempt). For fixed controls, query `proxy.reservedRegions(kind: .division)` in a `GeometryReader` (27.1) and nudge them out of `frame`. Query `.occlusion` for the camera regions.
8. **Sheets.** Guest assignment and paywall sheets present centered on the inner display and move off the fold on their own. A sheet that is open when the user unfolds stays presented. Decide per sheet whether it should stay a sheet or become the side pane, and keep its draft state in the model. Consider `.presentationPlacement(.trailing)` (27.0) for an inspector-like guest picker. Check `presentationDetents` behavior on the inner display.
9. **Geometry.** Derive the 24 pt = 1 ft canvas fit and any column counts from container size (`GeometryReader`, `onGeometryChange`), never from screen size. Prefer even column counts for grids on the inner display.
10. **Orientation.** The project's iPhone orientations are portrait + landscape. The inner display will present both regardless. The outer display in landscape is compact/compact and only 466 pt tall; make sure the editor is usable there.
11. **Scene restoration.** Fold / unfold needs none. For real scene disconnects, persist the open event, selected tab and selected table with `@SceneStorage` or an `NSUserActivity`.
12. **Hinge API.** Not needed for this layout. Use `onHingeChange` (27.1) only for decoration or input.
13. **Test matrix** in Device Hub with an iPhone Duo simulator on iOS 27.2: closed portrait and landscape; open landscape and portrait; partially open in both; fold and unfold mid-drag, mid-text-entry, with a sheet up, with a confirmation dialog up, and during an AI import; Split View on left and right; Dynamic Type at AX sizes; RTL. Confirm the Liquid Glass tab bar tint still reads correctly when the tab bar is vertical.
14. **App Store.** Capture Duo screenshots for both displays to earn the badge; required from April 2027 for apps built with the iOS 27.1 SDK or later.

---

## 9. Open questions to settle on the simulator

- Numeric safe-area insets on each display, pose and orientation.
- Width of the active fold division region and its `margins`.
- Which edge the vertical bar uses in outer landscape, both rotations.
- Size class of a half-width Split View scene on the inner display.
- Keyboard presentation on the inner display, flat and partially folded.
- Sheet width / detents on the inner display.
- Actual behavior of a portrait-only declaration on the inner display (Apple's statements conflict).
- Hinge angle at which the system switches between outer and inner display.
- Whether `scenePhase` changes at all during a fold.
