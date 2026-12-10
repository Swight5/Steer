import Foundation

public struct UtilityIdea: Identifiable, Hashable, Sendable {
    public let id: String
    public let number: Int
    public let device: SteerDeviceKind
    public let category: String
    public let title: String
    public let description: String
    public let liveMode: SteerModeID?

    public init(
        number: Int,
        device: SteerDeviceKind,
        category: String,
        title: String,
        description: String,
        liveMode: SteerModeID? = nil
    ) {
        self.id = "\(device.rawValue)-\(number)"
        self.number = number
        self.device = device
        self.category = category
        self.title = title
        self.description = description
        self.liveMode = liveMode
    }
}

public enum UtilityCatalog {
    public static let allIdeas: [UtilityIdea] = airPodsMaxIdeas + airPodsProIdeas + magicMouseIdeas + appleEcosystemIdeas

    public static func ideas(for device: SteerDeviceKind) -> [UtilityIdea] {
        switch device {
        case .airPodsMax: return airPodsMaxIdeas
        case .airPodsPro: return airPodsProIdeas
        case .magicMouse: return magicMouseIdeas
        case .hybrid: return appleEcosystemIdeas
        }
    }

    // MARK: - 55 AirPods Max Utilities
    public static let airPodsMaxIdeas: [UtilityIdea] = [
        .init(number: 1, device: .airPodsMax, category: "Games", title: "Racing Steering Wheel", description: "Hold both earcups like a wheel to steer games left/right with auto-switch on game focus.", liveMode: .maxRacingWheel),
        .init(number: 2, device: .airPodsMax, category: "Games", title: "Flight Yoke (Pitch + Roll)", description: "Tilt forward/back to pitch and turn left/right to bank in flight simulators."),
        .init(number: 3, device: .airPodsMax, category: "Games", title: "Boat / Submarine Helm", description: "Heavily damped steering response with smooth rudder return for maritime games."),
        .init(number: 4, device: .airPodsMax, category: "Games", title: "Mario Kart Drift-Flick", description: "Forward push triggers hop/drift while wheel angle holds the drift line."),
        .init(number: 5, device: .airPodsMax, category: "Games", title: "FPS Lean-Peek Controller", description: "Wear on head and lean slightly left/right to trigger Q/E corner peeks."),
        .init(number: 6, device: .airPodsMax, category: "Games", title: "3D Camera Orbit Wheel", description: "Rotate AirPods Max to orbit 3D viewports in Blender, Spline, or games."),
        .init(number: 7, device: .airPodsMax, category: "Games", title: "2D Platformer Tilt-Walk", description: "Gentle tilt walks left/right; quick upward flick jumps."),
        .init(number: 8, device: .airPodsMax, category: "Games", title: "Rhythm Air-Drums", description: "Sharp downward acceleration spikes fire drum hits or MIDI notes."),
        .init(number: 9, device: .airPodsMax, category: "Games", title: "Pinball Flippers & Nudge", description: "Tilt left/right activates flippers; crisp forward push nudges the table."),
        .init(number: 10, device: .airPodsMax, category: "Games", title: "Retro Paddle Controller", description: "Direct 1:1 steering angle mapped to horizontal Pong/Breakout paddle."),
        .init(number: 11, device: .airPodsMax, category: "Cursor", title: "Wheel Cursor + Push/Pull Click", description: "Move cursor with wheel tilt; forward push = Single Click, back pull = Double Click.", liveMode: .maxWheelCursor),
        .init(number: 12, device: .airPodsMax, category: "Cursor", title: "Precision Scroll Wheel", description: "Turn like a giant physical jog wheel for smooth continuous scrolling.", liveMode: .maxScrollWheel),
        .init(number: 13, device: .airPodsMax, category: "Cursor", title: "Window & Space Switcher", description: "Twist left/right to swipe macOS Spaces; tilt up for Mission Control.", liveMode: .maxSpaceSwitcher),
        .init(number: 14, device: .airPodsMax, category: "Cursor", title: "Canvas Zoom Loupe", description: "Rotate clockwise/counter-clockwise to zoom smoothly (⌘+ / ⌘-).", liveMode: .maxZoomLoupe),
        .init(number: 15, device: .airPodsMax, category: "Cursor", title: "Browser Tab Carousel", description: "Spin through browser tabs (⌃Tab / ⌃⇧Tab) and push forward to land."),
        .init(number: 16, device: .airPodsMax, category: "Cursor", title: "App Switcher (⌘Tab) Dial", description: "Hold tilt to bring up ⌘Tab and rotate wheel to pick an app."),
        .init(number: 17, device: .airPodsMax, category: "Cursor", title: "PDF / Manga Page Turner", description: "Subtle flick right/left flips pages while leaning back comfortably."),
        .init(number: 18, device: .airPodsMax, category: "Cursor", title: "Undo / Redo Time-Turn Dial", description: "Twist counter-clockwise to Undo (⌘Z), clockwise to Redo (⌘⇧Z)."),
        .init(number: 19, device: .airPodsMax, category: "Cursor", title: "Code Diff Stepper", description: "Tilt left/right to hop through git hunks or find results hands-free."),
        .init(number: 20, device: .airPodsMax, category: "Cursor", title: "Copy / Paste Toss", description: "Pull back toward yourself to Copy (⌘C), push forward to Paste (⌘V)."),
        .init(number: 21, device: .airPodsMax, category: "Cursor", title: "Quick Look Peek", description: "Push forward on selected Finder files to toggle Quick Look preview."),
        .init(number: 22, device: .airPodsMax, category: "Cursor", title: "Split-Screen Window Snapper", description: "Sharp flick left/right snaps active window to left or right half."),
        .init(number: 23, device: .airPodsMax, category: "Cursor", title: "Screenshot Snipper", description: "Twist + push triggers macOS area screenshot capture (⌘⇧4)."),
        .init(number: 24, device: .airPodsMax, category: "Cursor", title: "Spotlight Summoner", description: "Crisp upward lift launches Spotlight (⌘Space) or Raycast."),
        .init(number: 25, device: .airPodsMax, category: "Cursor", title: "Desk Pick-Up Wake", description: "Picking up AirPods Max wakes display; resting flat dims automatically."),
        .init(number: 26, device: .airPodsMax, category: "Creative", title: "Giant Volume & Media Dial", description: "Rotate like a studio monitor knob for volume; push = Play/Pause; flick = Prev/Next.", liveMode: .maxVolumeDial),
        .init(number: 27, device: .airPodsMax, category: "Creative", title: "Presentation Slide Clicker", description: "Flick right/left for Next/Prev slide; push forward to click.", liveMode: .maxPresentationClicker),
        .init(number: 28, device: .airPodsMax, category: "Creative", title: "Video Jog/Shuttle Wheel", description: "Gentle twist for 1x frame scrub, wide twist for 4x/8x timeline shuttle."),
        .init(number: 29, device: .airPodsMax, category: "Creative", title: "DJ Crossfader / EQ Filter", description: "Sweep MIDI CC values smoothly by rotating AirPods Max."),
        .init(number: 30, device: .airPodsMax, category: "Creative", title: "Air Theremin / Pitch Bend", description: "Roll controls pitch bend, pitch controls vibrato modulation."),
        .init(number: 31, device: .airPodsMax, category: "Creative", title: "Photo Exposure Knob", description: "Twist to fine-tune Lightroom/Photos sliders with physical precision."),
        .init(number: 32, device: .airPodsMax, category: "Creative", title: "Dynamic Brush Size Dial", description: "Rotate to send [ and ] to resize brushes live in Photoshop/Figma."),
        .init(number: 33, device: .airPodsMax, category: "Creative", title: "Color Wheel Hue Spinner", description: "Rotate through 360° to smoothly dial exact color hues."),
        .init(number: 34, device: .airPodsMax, category: "Creative", title: "Teleprompter Speed Lever", description: "Tilt forward/back to speed up or slow down scrolling scripts."),
        .init(number: 35, device: .airPodsMax, category: "Creative", title: "Metronome Tap-Tempo", description: "Push forward 4 times on the beat to lock BPM in music apps."),
        .init(number: 36, device: .airPodsMax, category: "Creative", title: "Podcast ±15s Skipper", description: "Quick flick right skips ads (+15s); flick left rewinds (-15s)."),
        .init(number: 37, device: .airPodsMax, category: "Creative", title: "Ambient Focus Mixer", description: "Tilt angle crossfades music vs rain/brown noise levels."),
        .init(number: 38, device: .airPodsMax, category: "Creative", title: "Display Brightness Dimmer", description: "Twist wheel smoothly to raise or lower Mac screen brightness."),
        .init(number: 39, device: .airPodsMax, category: "Creative", title: "Demo Laser Spotlight", description: "Aim headphones to move a glowing highlight circle during screen shares."),
        .init(number: 40, device: .airPodsMax, category: "Creative", title: "360° Street View Explorer", description: "Hold up and physically turn to pan around 360° panoramas."),
        .init(number: 41, device: .airPodsMax, category: "Wellness", title: "Ergonomic Posture Coach", description: "Tracks forward neck slouch while worn and nudges you gently.", liveMode: .maxPostureCoach),
        .init(number: 42, device: .airPodsMax, category: "Wellness", title: "Guided Neck Stretch Timer", description: "Verifies full left/right/up/down neck stretches using live IMU angles."),
        .init(number: 43, device: .airPodsMax, category: "Wellness", title: "Pomodoro Flip-Timer", description: "Lay cups flat = Focus sprint; stand upright = Break timer."),
        .init(number: 44, device: .airPodsMax, category: "Wellness", title: "4-7-8 Breathing Pacer", description: "Gentle tilt rhythm synced to calming visual breathing rings."),
        .init(number: 45, device: .airPodsMax, category: "Wellness", title: "Digital Carpenter Level", description: "Rest AirPods Max on any surface to read tilt to 0.1°."),
        .init(number: 46, device: .airPodsMax, category: "Fun", title: "Gyro Marble Maze Fidget", description: "Tilt headphones to roll a virtual marble on screen during calls."),
        .init(number: 47, device: .airPodsMax, category: "Calls", title: "Zoom / Meet Mute Nod", description: "Quick double-tilt toggles microphone mute instantly."),
        .init(number: 48, device: .airPodsMax, category: "Smart", title: "RSSI Walk-Away Auto-Lock", description: "Locks Mac automatically when AirPods Max signal fades as you walk away."),
        .init(number: 49, device: .airPodsMax, category: "Smart", title: "Stand-Up Auto-Pause", description: "Detects standing up + walking away and pauses active video."),
        .init(number: 50, device: .airPodsMax, category: "Smart", title: "Desk Knock Trigger", description: "Leave on desk to detect double desk-knocks and fire custom shortcuts."),
        .init(number: 51, device: .airPodsMax, category: "Smart", title: "Secret Rhythm Macro", description: "Push a custom rhythm pattern to launch your coding workspace."),
        .init(number: 52, device: .airPodsMax, category: "Fun", title: "Head-Bob Music BPM", description: "Measures rhythmic head-bobbing tempo while vibing to music."),
        .init(number: 53, device: .airPodsMax, category: "Wellness", title: "Late-Night Doze Detector", description: "Detects head-drop while watching late videos and auto-pauses + dims."),
        .init(number: 54, device: .airPodsMax, category: "Fun", title: "Shake Dice / Coin Flip", description: "Shake AirPods Max to roll a D20 or flip a coin in the Menu Bar."),
        .init(number: 55, device: .airPodsMax, category: "Utility", title: "Angle Protractor Gauge", description: "Zero on any reference plane and measure physical rotation angles.")
    ]

    // MARK: - 55 AirPods Pro Utilities
    public static let airPodsProIdeas: [UtilityIdea] = [
        .init(number: 1, device: .airPodsPro, category: "Hands-Free", title: "Hands-Free Head Cursor", description: "Glide cursor smoothly with subtle head movements; nod = Click, pull = Double Click.", liveMode: .proHeadCursor),
        .init(number: 2, device: .airPodsPro, category: "Hands-Free", title: "Nod & Shake Confirm", description: "Quick nod presses Return; quick head shake presses Escape.", liveMode: .proNodShakeConfirm),
        .init(number: 3, device: .airPodsPro, category: "Hands-Free", title: "Reader Auto-Scroller", description: "Tilt chin slightly down to scroll long articles/code; level head to pause.", liveMode: .proReaderScroller),
        .init(number: 4, device: .airPodsPro, category: "Hands-Free", title: "Ear-Tilt Tab Switcher", description: "Quick ear-to-shoulder tilt right/left flips browser & IDE tabs.", liveMode: .proEarTiltTabs),
        .init(number: 5, device: .airPodsPro, category: "Hands-Free", title: "Autocomplete Nod Acceptor", description: "Subtle nod presses Tab to accept AI/IDE inline code suggestions."),
        .init(number: 6, device: .airPodsPro, category: "Hands-Free", title: "Look-to-Monitor Cursor Warp", description: "Turn your head toward a second display and warp the cursor straight there."),
        .init(number: 7, device: .airPodsPro, category: "Hands-Free", title: "PR / Diff Hands-Free Reviewer", description: "Tilt to scroll diffs, nod to mark reviewed, shake to jump back."),
        .init(number: 8, device: .airPodsPro, category: "Hands-Free", title: "Notification Shake-Dismiss", description: "Quick head shake clears macOS notification banners effortlessly."),
        .init(number: 9, device: .airPodsPro, category: "Hands-Free", title: "Chin-Up Dictation Trigger", description: "Quick upward glance triggers macOS Dictation or Spotlight while hands are busy."),
        .init(number: 10, device: .airPodsPro, category: "Hands-Free", title: "Cooking Recipe Scroller", description: "Keep messy hands off keyboard; tilt head to scroll recipe steps."),
        .init(number: 11, device: .airPodsPro, category: "Hands-Free", title: "Sheet Music Page Turner", description: "Play guitar or piano and turn PDF sheet music with a tiny head flick."),
        .init(number: 12, device: .airPodsPro, category: "Hands-Free", title: "Build Log Scroller", description: "Lean back with coffee and scroll long terminal outputs hands-free."),
        .init(number: 13, device: .airPodsPro, category: "Hands-Free", title: "Inbox Swipe Triage", description: "Nod = Archive/Keep, Shake = Skip/Delete through email queues."),
        .init(number: 14, device: .airPodsPro, category: "Hands-Free", title: "Anki Flashcard Reviewer", description: "Nod = Good, Double-Nod = Easy, Shake = Again, Look Up = Flip card."),
        .init(number: 15, device: .airPodsPro, category: "Hands-Free", title: "Wrist-Rest Accessibility Mode", description: "Zero-hand cursor & click mode for giving tired wrists a break."),
        .init(number: 16, device: .airPodsPro, category: "Micro-Wand", title: "Air-Wand Micro-Pointer", description: "Hold one 5g AirPod Pro in your fingers like a magic wand to point & click.", liveMode: .proAirWand),
        .init(number: 17, device: .airPodsPro, category: "Micro-Wand", title: "Stealth Palm Slide Clicker", description: "Conceal one bud in your palm; subtle wrist flick advances keynote slides."),
        .init(number: 18, device: .airPodsPro, category: "Micro-Wand", title: "Finger-Twist Volume Dial", description: "Pinch one bud and twist your wrist clockwise/CCW for silent volume control."),
        .init(number: 19, device: .airPodsPro, category: "Micro-Wand", title: "Air-Conductor Tempo Baton", description: "Wave one bud like a conductor to control playback speed or visualizers."),
        .init(number: 20, device: .airPodsPro, category: "Micro-Wand", title: "Blanket / Pocket Feed Scroller", description: "Hold bud under a blanket; gentle tilt scrolls Shorts/Reels/YouTube."),
        .init(number: 21, device: .airPodsPro, category: "Micro-Wand", title: "Wrist-Flick Media Remote", description: "Tiny wrist flick left/right = Prev/Next track; forward jab = Play/Pause."),
        .init(number: 22, device: .airPodsPro, category: "Micro-Wand", title: "Air-Pen Doodle Wand", description: "Trace shapes in mid-air with one bud to draw on a digital canvas."),
        .init(number: 23, device: .airPodsPro, category: "Micro-Wand", title: "Micro Arcade Joystick", description: "Hold one bud upright like a mini joystick to steer casual games."),
        .init(number: 24, device: .airPodsPro, category: "Micro-Wand", title: "Remote Webcam Shutter", description: "Step back for a photo and flick one AirPod Pro bud to snap."),
        .init(number: 25, device: .airPodsPro, category: "Micro-Wand", title: "Closed-Fist Dice Shaker", description: "Shake a bud in your fist to roll random decisions in the Menu Bar."),
        .init(number: 26, device: .airPodsPro, category: "Games", title: "Sim Racing Free-Look", description: "Turn head slightly to glance at mirrors or apexes in racing/flight sims."),
        .init(number: 27, device: .airPodsPro, category: "Games", title: "FPS Subtle Corner Lean", description: "Slight head tilt left/right sends Q/E peek inputs automatically."),
        .init(number: 28, device: .airPodsPro, category: "Games", title: "3D Window Parallax View", description: "Shift your head side-to-side to look around 3D scenes like a hologram."),
        .init(number: 29, device: .airPodsPro, category: "Games", title: "Rhythm Head-Bang Beat", description: "Rhythmic nods trigger Spacebar beats in rhythm games."),
        .init(number: 30, device: .airPodsPro, category: "Games", title: "Endless Runner Head-Dodge", description: "Tilt head left/right to dodge lanes in Subway Surfers / web runners."),
        .init(number: 31, device: .airPodsPro, category: "Games", title: "Spatial Audio Training", description: "Turn head toward directional audio cues in spatial reflex mini-games."),
        .init(number: 32, device: .airPodsPro, category: "Games", title: "4-Quadrant Quick Inventory", description: "Quick diagonal glance selects weapon/tool slots 1–4."),
        .init(number: 33, device: .airPodsPro, category: "Games", title: "Look-to-Mic Push-to-Talk", description: "Face monitor/mic to unmute Discord PTT; look away to auto-mute."),
        .init(number: 34, device: .airPodsPro, category: "Games", title: "Lean-In Board Zoom", description: "Lean forward slightly to zoom in on strategy maps or chess boards."),
        .init(number: 35, device: .airPodsPro, category: "Games", title: "RPG Dialogue Nod", description: "Nod calmly to advance visual novel or RPG dialogue lines."),
        .init(number: 36, device: .airPodsPro, category: "Calls", title: "Zoom Smart Mute & React", description: "Double-shake toggles mic mute; double-nod triggers 👍 reaction."),
        .init(number: 37, device: .airPodsPro, category: "Wellness", title: "All-Day Invisible Posture Guard", description: "Feather-light neck-angle coach running silently while you work."),
        .init(number: 38, device: .airPodsPro, category: "Wellness", title: "20-20-20 Eye-Break Verifier", description: "Reminds you every 20 min and verifies you actually turned away for 20s."),
        .init(number: 39, device: .airPodsPro, category: "Fitness", title: "Call-Pacing Step Counter", description: "Counts steps while pacing around your room on calls."),
        .init(number: 40, device: .airPodsPro, category: "Fitness", title: "Desk-Break Squat Counter", description: "Counts vertical squat/push-up reps cleanly using vertical acceleration."),
        .init(number: 41, device: .airPodsPro, category: "Fitness", title: "Cardio Burst Tracker", description: "Logs quick 60-second jumping-jack energy breaks between tasks."),
        .init(number: 42, device: .airPodsPro, category: "Smart", title: "Walk-Away Auto-Pause & Lock", description: "Detects walking away + RSSI drop to pause video and lock Mac."),
        .init(number: 43, device: .airPodsPro, category: "Smart", title: "Sit-Back Auto-Resume", description: "Resumes paused video automatically when you sit back down."),
        .init(number: 44, device: .airPodsPro, category: "Wellness", title: "Study Drowsiness Chime", description: "Catches head-nodding micro-naps during late-night sessions."),
        .init(number: 45, device: .airPodsPro, category: "Wellness", title: "Meditation Stillness Meter", description: "Scores micro-motion stillness during 5-minute mindfulness breaks."),
        .init(number: 46, device: .airPodsPro, category: "Wellness", title: "Hydration Tilt Logger", description: "Detects classic head-tilt-back water sips and tracks daily hydration."),
        .init(number: 47, device: .airPodsPro, category: "Wellness", title: "PT Neck Mobility Rings", description: "Interactive daily neck mobility check with live range-of-motion arcs."),
        .init(number: 48, device: .airPodsPro, category: "Smart", title: "Focus-Follows-Head Display", description: "Automatically activates whichever monitor you physically face."),
        .init(number: 49, device: .airPodsPro, category: "Smart", title: "Glance Brightness Boost", description: "Brief tilt up boosts dim screen temporarily while reading fine print."),
        .init(number: 50, device: .airPodsPro, category: "Media", title: "Podcast Speed Nudger", description: "Double-tilt right speeds up playback; double-tilt left slows it down."),
        .init(number: 51, device: .airPodsPro, category: "Creative", title: "Voice Memo Bookmark Nod", description: "Nod while recording notes to drop instant timestamps."),
        .init(number: 52, device: .airPodsPro, category: "Wellness", title: "Active Break Verifier", description: "Confirms you actually stood up and moved during Pomodoro breaks."),
        .init(number: 53, device: .airPodsPro, category: "Fun", title: "Chair-Spin RPM Gauge", description: "Displays live chair-spinning angular speed in the Menu Bar for fun."),
        .init(number: 54, device: .airPodsPro, category: "Smart", title: "Left vs Right Bud Profiles", description: "Uses sensorLocation: Left bud only = Work Mode; Right bud only = Media Mode."),
        .init(number: 55, device: .airPodsPro, category: "Hybrid", title: "Hybrid Air Mouse Aim Core", description: "Wear AirPods Pro to aim cursor while clicking/scrolling with Magic Mouse in mid-air!", liveMode: .hybridAirMouse)
    ]

    // MARK: - 55 Chuck's Magic Mouse Utilities
    public static let magicMouseIdeas: [UtilityIdea] = [
        .init(number: 1, device: .magicMouse, category: "Mid-Air", title: "Mid-Air Thumb Trackpad", description: "Hold Magic Mouse in mid-air! Slide thumb on capacitive glass to glide cursor, tap/click to click, 2-finger scroll.", liveMode: .mouseMidAirTrackpad),
        .init(number: 2, device: .magicMouse, category: "Mid-Air", title: "Hybrid Air Mouse Trigger", description: "Hold Magic Mouse in mid-air for tactile click/drag/scroll while AirPods IMU aims cursor in 3D space!", liveMode: .hybridAirMouse),
        .init(number: 3, device: .magicMouse, category: "Mid-Air", title: "Couch Media & TV Remote", description: "Hold from couch: thumb swipe Up/Down = Volume, Left/Right = Seek/Track, Tap = Play/Pause, 2-finger tap = Mute.", liveMode: .mouseCouchRemote),
        .init(number: 4, device: .magicMouse, category: "Mid-Air", title: "Fidget Timeline Scrub Deck", description: "Hold like a smooth pebble remote; glide thumb up/down to scrub videos & timelines.", liveMode: .mouseFidgetScrub),
        .init(number: 5, device: .magicMouse, category: "Multi-Touch", title: "3-Finger & Edge Macro Pad", description: "3-finger tap = Mission Control, 3-finger swipe = Spaces, 4-finger tap = Screenshot, right-edge = Volume.", liveMode: .mouseMacroPad),
        .init(number: 6, device: .magicMouse, category: "Mid-Air", title: "Mid-Air Slide Clicker", description: "Hold in palm during talks: tap right = Next slide, tap left = Prev slide, slide thumb = Scroll notes."),
        .init(number: 7, device: .magicMouse, category: "Mid-Air", title: "One-Handed Reading Pebble", description: "Lounge back holding mouse like a Kindle clicker; thumb glide scrolls effortlessly."),
        .init(number: 8, device: .magicMouse, category: "Mid-Air", title: "Absolute Mini Signature Pad", description: "Maps capacitive glass directly 1:1 to a compact floating sketch/signature pad."),
        .init(number: 9, device: .magicMouse, category: "Mid-Air", title: "Dual-Edge Brightness & Volume", description: "Slide left glass edge for Brightness, right glass edge for Volume in mid-air."),
        .init(number: 10, device: .magicMouse, category: "Mid-Air", title: "Mid-Air Pinch Zoom Loupe", description: "2-finger pinch on Magic Mouse glass smoothly zooms maps, photos, and PDFs."),
        .init(number: 11, device: .magicMouse, category: "Mid-Air", title: "2-Finger App Switcher Wheel", description: "Circular 2-finger rub cycles ⌘Tab apps smoothly from across the room."),
        .init(number: 12, device: .magicMouse, category: "Mid-Air", title: "Couch Browser Tab Surfer", description: "2-finger tap closes/reopens tabs, 3-finger swipe goes Back/Forward."),
        .init(number: 13, device: .magicMouse, category: "Mid-Air", title: "Bedside Night Dimmer", description: "Single downward thumb stroke dims screen to zero and pauses late-night audio."),
        .init(number: 14, device: .magicMouse, category: "Mid-Air", title: "4-Zone Quick Emoji Pad", description: "Tap 4 corners of the glass surface for instant Slack/chat emoji reactions."),
        .init(number: 15, device: .magicMouse, category: "Mid-Air", title: "3-Finger Window Snapper", description: "Flick 3 fingers Left/Right/Up to snap active window to halves or fullscreen."),
        .init(number: 16, device: .magicMouse, category: "Multi-Touch", title: "True Middle-Click (3-Finger Tap)", description: "Adds native middle-click to open background tabs and orbit 3D apps."),
        .init(number: 17, device: .magicMouse, category: "Multi-Touch", title: "Silent Soft-Tap Click", description: "Zero-noise capacitive tap-to-click for quiet libraries and late nights."),
        .init(number: 18, device: .magicMouse, category: "Multi-Touch", title: "2-Finger Dictionary Lookup", description: "Gentle 2-finger tap triggers macOS Quick Look / word definition."),
        .init(number: 19, device: .magicMouse, category: "Multi-Touch", title: "4-Finger Boss-Key / Lock", description: "4-finger tap instantly hides all apps (⌘⌥H) or locks screen."),
        .init(number: 20, device: .magicMouse, category: "Multi-Touch", title: "Always-On Right-Edge Volume", description: "Dedicated 15% right edge strip adjusts Mac volume from any app."),
        .init(number: 21, device: .magicMouse, category: "Multi-Touch", title: "Turbo Left-Edge File Scroller", description: "Slide along left edge to zip instantly across 10,000-line files."),
        .init(number: 22, device: .magicMouse, category: "Multi-Touch", title: "Top-Arc Tab Scrubber", description: "Slide horizontally across top 20% of glass to scrub through browser tabs."),
        .init(number: 23, device: .magicMouse, category: "Multi-Touch", title: "Bottom-Arc Undo/Redo Strip", description: "Swipe near bottom edge left/right for instant ⌘Z / ⌘⇧Z."),
        .init(number: 24, device: .magicMouse, category: "Multi-Touch", title: "iPod Classic Click-Wheel", description: "Draw circles with one finger on the glass to scroll infinitely."),
        .init(number: 25, device: .magicMouse, category: "Multi-Touch", title: "2-Finger Canvas Twist", description: "Twist two fingers on glass to rotate artboards in Figma/Photoshop."),
        .init(number: 26, device: .magicMouse, category: "Multi-Touch", title: "Flat-Palm Instant Mute/Pause", description: "Rest whole palm across the glass (large ellipse) to mute and pause immediately."),
        .init(number: 27, device: .magicMouse, category: "Multi-Touch", title: "Double-Tap Center = Spotlight", description: "Launch Spotlight without moving hands back to the keyboard."),
        .init(number: 28, device: .magicMouse, category: "Multi-Touch", title: "Triple-Tap Clean Paste", description: "Pastes clipboard plain text without messy formatting."),
        .init(number: 29, device: .magicMouse, category: "Multi-Touch", title: "2-Finger Vertical App Exposé", description: "2-finger swipe down opens App Exposé; swipe up opens Mission Control."),
        .init(number: 30, device: .magicMouse, category: "Multi-Touch", title: "Sniper Slow-Mo Precision", description: "Hold 2nd finger while dragging for 5x ultra-fine pixel precision."),
        .init(number: 31, device: .magicMouse, category: "Multi-Touch", title: "Rocker Gesture Back/Forward", description: "Hold left side + tap right side for instant browser forward/back."),
        .init(number: 32, device: .magicMouse, category: "Multi-Touch", title: "Pinch Font-Size Scaler", description: "Pinch on glass to zoom text size (⌘+/⌘-) in editors and terminals."),
        .init(number: 33, device: .magicMouse, category: "Multi-Touch", title: "Glass Letter Shortcuts", description: "Trace C, V, or W on the capacitive surface while holding Option to trigger actions."),
        .init(number: 34, device: .magicMouse, category: "Multi-Touch", title: "6-Zone Invisible Stream Deck", description: "Maps 2×3 glass zones to OBS scene switches, Discord mute, or shortcuts."),
        .init(number: 35, device: .magicMouse, category: "Multi-Touch", title: "Touch-Hold Copy / Tap Paste", description: "Hold 2 fingers for 0.4s to copy selection, tap 2 fingers elsewhere to paste."),
        .init(number: 36, device: .magicMouse, category: "Creative", title: "XY MIDI Kaoss Synth Pad", description: "Slide finger X/Y for live filter cutoff & resonance; finger size = velocity."),
        .init(number: 37, device: .magicMouse, category: "Creative", title: "DJ Vinyl Scratch Surface", description: "Rub back-and-forth on smooth glass to scratch audio playback."),
        .init(number: 38, device: .magicMouse, category: "Creative", title: "4-Pad Finger Drum Surface", description: "Tap 4 touch quadrants with multiple fingers to trigger drum samples."),
        .init(number: 39, device: .magicMouse, category: "Creative", title: "Virtual Harp / Guitar Strum", description: "Strum finger across virtual strings laid vertically on the mouse top."),
        .init(number: 40, device: .magicMouse, category: "Creative", title: "Dual-Axis Photo Tuner", description: "Slide X for Exposure and Y for Contrast simultaneously in photo editors."),
        .init(number: 41, device: .magicMouse, category: "Creative", title: "3D Orbit + Pan + Zoom Pad", description: "1 finger orbits, 2 fingers pan, pinch zooms in 3D design tools."),
        .init(number: 42, device: .magicMouse, category: "Creative", title: "Live Brush Opacity Strip", description: "Slide second finger while painting to smoothly modulate brush opacity."),
        .init(number: 43, device: .magicMouse, category: "Creative", title: "HSB Glass Color Picker", description: "X = Hue, Y = Saturation, 2-finger Y = Brightness on the glass top."),
        .init(number: 44, device: .magicMouse, category: "Games", title: "Sideways Mini Gamepad", description: "Hold Magic Mouse sideways: left thumb slides X to steer, right thumb taps gas/jump!"),
        .init(number: 45, device: .magicMouse, category: "Games", title: "Twin-Zone Aim & Fire", description: "Thumb glides to aim on upper glass; physical click fires in casual games."),
        .init(number: 46, device: .magicMouse, category: "Games", title: "Inertial Strategy Map Pan", description: "Flick glass with momentum to glide across huge RTS/Civ maps."),
        .init(number: 47, device: .magicMouse, category: "Games", title: "Ergonomic Steady-Click Burst", description: "Hold 3 fingers + click for steady accessible clicking in idle games."),
        .init(number: 48, device: .magicMouse, category: "Games", title: "Dual-Zone Rhythm Tapper", description: "Alternating index & middle taps on left/right glass for high-BPM rhythm games."),
        .init(number: 49, device: .magicMouse, category: "Fun", title: "Live Capacitive Touch Heatmap", description: "Glowing real-time finger blob & orientation visualizer inside Steer Studio."),
        .init(number: 50, device: .magicMouse, category: "Fun", title: "Mid-Air Zen Ripple Toy", description: "Glide fingers over the glass while thinking to create calm on-screen water ripples."),
        .init(number: 51, device: .magicMouse, category: "Utility", title: "Docked MacBook Backup Trackpad", description: "Use Magic Mouse on your knee or armrest as a full multi-touch trackpad."),
        .init(number: 52, device: .magicMouse, category: "Wellness", title: "3-Finger Pomodoro Reset", description: "Rest 3 fingers for 2 seconds to start a 25-minute focus sprint."),
        .init(number: 53, device: .magicMouse, category: "Utility", title: "Scrub-Number Unit Converter", description: "Slide thumb up/down to scrub values live in a popover converter."),
        .init(number: 54, device: .magicMouse, category: "Smart", title: "Multi-Touch Secret Pattern", description: "Tap a custom 3-step finger pattern to run your favorite Apple Shortcut."),
        .init(number: 55, device: .magicMouse, category: "Wellness", title: "Zero-Fatigue Feather Touch", description: "Replaces heavy physical clicks with feather-light capacitive taps & inertia.")
    ]

    // MARK: - 50 Apple Ecosystem & Multi-Device Utilities
    public static let appleEcosystemIdeas: [UtilityIdea] = [
        // Seamless & Hybrid Air Cursor
        .init(number: 1, device: .hybrid, category: "Air Cursor", title: "Seamless Air Cursor + Mouse Coexistence", description: "Glide cursor with AirPods head tracking right alongside your physical mouse and trackpad with zero fighting or mode switching.", liveMode: .seamlessMultiInput),
        .init(number: 2, device: .hybrid, category: "Air Cursor", title: "Hybrid Air Mouse (AirPods + Magic Mouse)", description: "Aim in 3D space using AirPods 6-DoF IMU while holding Magic Mouse in mid-air for tactile click, drag & thumb scroll.", liveMode: .hybridAirMouse),
        .init(number: 3, device: .hybrid, category: "Air Cursor", title: "Chin-Dip Hands-Free Window Drag", description: "Dip your chin gently for 0.38s to grab windows, files, or sliders (.leftMouseDragged) and glide them smoothly across displays.", liveMode: .seamlessMultiInput),
        .init(number: 4, device: .hybrid, category: "Air Cursor", title: "Camera-Powered AirType Studio", description: "Press ⌥T to float a bottom-screen translucent keyboard driven by Mac camera + Apple Vision hand pose + iPhone-style Bayesian key snapping.", liveMode: .seamlessMultiInput),
        .init(number: 5, device: .hybrid, category: "Air Cursor", title: "Zero-Touch Edge & Ear-Tilt Scroll", description: "Rest cursor in top/bottom 7% screen edge or tilt ±14° toward either ear to butter-scroll code, PDFs, and web pages.", liveMode: .seamlessMultiInput),

        // AirPods 3 / AirPods 4 / Beats Spatial IMU
        .init(number: 6, device: .hybrid, category: "AirPods 3 & 4", title: "AirPods 3 & 4 Native Head Cursor", description: "Open-ear Spatial Audio AirPods 3 & 4 (ANC) stream full 6-DoF IMU via CMHeadphoneMotionManager for feather-light all-day cursor control.", liveMode: .proHeadCursor),
        .init(number: 7, device: .hybrid, category: "AirPods 3 & 4", title: "AirPods 4 Hands-Free Notification Triage", description: "Nod to open or reply to incoming macOS banners, shake subtly to dismiss while keeping hands on coffee or instruments.", liveMode: .proNodShakeConfirm),
        .init(number: 8, device: .hybrid, category: "Beats Spatial", title: "Beats Studio Pro Over-Ear Wheel", description: "Beats Studio Pro exposes Apple CoreMotion 6-DoF IMU — hold it like a lightweight racing wheel or head cursor on macOS!", liveMode: .maxRacingWheel),
        .init(number: 9, device: .hybrid, category: "Beats Spatial", title: "Beats Fit Pro Gym & Desk Controller", description: "Wingtip-locked Beats Fit Pro earbuds stay rock-solid during brisk snap-flick window swipes and upward Mission Control surges.", liveMode: .proHeadCursor),
        .init(number: 10, device: .hybrid, category: "Beats Spatial", title: "Powerbeats Pro 2 Ear-Hook Head Mouse", description: "Secure ear-hook IMU tracking ideal for active accessibility setups, standing desks, and walking-pad Mac workstations.", liveMode: .proHeadCursor),

        // iPhone (9-DoF IMU + Magnetometer + LiDAR + Continuity Camera)
        .init(number: 11, device: .hybrid, category: "iPhone", title: "iPhone 100 Hz 9-DoF Drift-Free Air Cursor", description: "Unlike AirPods (6-DoF), iPhone packs a magnetometer + 100 Hz IMU — stream UDP packets over local Wi-Fi for laser-locked Air Cursor aiming."),
        .init(number: 12, device: .hybrid, category: "iPhone", title: "iPhone Pocket Formula-1 Steering Wheel", description: "Hold iPhone sideways with both thumbs on throttle/brake zones while streaming 100 Hz roll angle to Mac, Windows, or Linux racing games."),
        .init(number: 13, device: .hybrid, category: "iPhone", title: "iPhone Continuity Camera + AirType Ultra", description: "Mount iPhone on MagSafe over your MacBook lid via Continuity Camera for 60 FPS wide-angle Desk View AirType hand tracking!"),
        .init(number: 14, device: .hybrid, category: "iPhone", title: "iPhone Action Button Macro Trigger", description: "Map iPhone Action Button via Shortcuts → local webhook to toggle Steer Pause, Calibrate, or Game Wheel from across the room."),
        .init(number: 15, device: .hybrid, category: "iPhone", title: "iPhone Haptic Touchpad & Drag Companion", description: "Use iPhone screen as a haptic left/right click + force-drag pad while AirPods Max or Pro handle effortless head aiming."),
        .init(number: 16, device: .hybrid, category: "iPhone", title: "iPhone MagSafe Desk Rotary Knob", description: "Place iPhone flat on a MagSafe puck and spin it smoothly like a giant weighted Surface Dial for timeline scrubbing or volume."),
        .init(number: 17, device: .hybrid, category: "iPhone", title: "iPhone LiDAR 3D Air-Distance Zoom", description: "Pro iPhones measure exact hand-to-screen depth via LiDAR to zoom Figma/Blender canvases by moving your palm closer or farther."),

        // iPad & Apple Pencil
        .init(number: 18, device: .hybrid, category: "iPad & Pencil", title: "iPad Sidecar + AirPods Head Pan Canvas", description: "Draw with Apple Pencil on iPad Sidecar while subtle AirPods head tilts pan, zoom, and rotate your Mac Photoshop/Figma canvas hands-free."),
        .init(number: 19, device: .hybrid, category: "iPad & Pencil", title: "Apple Pencil Pro Squeeze & Barrel-Roll Deck", description: "Use Apple Pencil Pro squeeze + barrel roll over Sidecar as a tactile brush-size, opacity, and undo dial paired with Steer."),
        .init(number: 20, device: .hybrid, category: "iPad & Pencil", title: "iPad Giant Flight Yoke & Telemetry Dashboard", description: "Hold iPad in landscape as a wide-grip flight yoke streaming pitch/roll while displaying live live telemetry gauges on screen."),
        .init(number: 21, device: .hybrid, category: "iPad & Pencil", title: "iPad Universal Control Multi-Screen Gaze Warp", description: "Turn your head toward your iPad beside your MacBook — AirPods yaw warps cursor straight across Universal Control borders!"),
        .init(number: 22, device: .hybrid, category: "iPad & Pencil", title: "iPad 24-Button Touch Stream Deck", description: "Dedicated iPad grid triggers Steer modes (Seamless, Racing Wheel, AirType, Scroll, Calibrate) over local Wi-Fi with one tap."),

        // Apple Watch
        .init(number: 23, device: .hybrid, category: "Apple Watch", title: "Apple Watch Double-Tap Air Clicker", description: "Use Apple Watch Series 9/10/Ultra pinch Double-Tap via companion bridge to fire left-clicks while your head aims the Mac cursor!"),
        .init(number: 24, device: .hybrid, category: "Apple Watch", title: "Apple Watch Digital Crown Micro-Scroller", description: "Spin your wrist Digital Crown for click-detent line-by-line code scrolling and precise video frame stepping."),
        .init(number: 25, device: .hybrid, category: "Apple Watch", title: "Apple Watch Wrist-Flick Slide Presenter", description: "Walk the stage hands-free: flick wrist right for Next Slide, flick left for Previous Slide, tap screen for laser pointer."),
        .init(number: 26, device: .hybrid, category: "Apple Watch", title: "Apple Watch Wrist-Twist Volume & Scrub", description: "Rotate forearm like turning a doorknob to smoothly dial Mac audio volume or scrub music timelines."),
        .init(number: 27, device: .hybrid, category: "Apple Watch", title: "Apple Watch Stand-Up & Walk-Away Guard", description: "Combine Watch unlock proximity with AirPods IMU stillness to pause media and lock your Mac the moment you leave your desk."),
        .init(number: 28, device: .hybrid, category: "Apple Watch", title: "Apple Watch Heart-Rate Focus Pacer", description: "Pairs elevated heart-rate spikes during intense debugging with subtle Steer break nudges and breathing rings."),

        // Magic Trackpad
        .init(number: 29, device: .hybrid, category: "Magic Trackpad", title: "Magic Trackpad Force-Click Precision Drag", description: "Keep Magic Trackpad beside your keyboard for tactile Force-Touch drag locking while AirPods sweep effortlessly across ultrawide monitors."),
        .init(number: 30, device: .hybrid, category: "Magic Trackpad", title: "Magic Trackpad 5-Finger Macro & Steer Switcher", description: "5-finger pinch toggles AirType; 4-finger tap calibrates Steer neutral pose instantly via MultitouchSupport."),
        .init(number: 31, device: .hybrid, category: "Magic Trackpad", title: "Magic Trackpad Mid-Air Couch Slate", description: "Hold standalone Bluetooth Magic Trackpad on your lap with Steer's edge-volume and 3-finger Space-snap strips enabled."),
        .init(number: 32, device: .hybrid, category: "Magic Trackpad", title: "Magic Trackpad Dual-Hand MIDI XY Surface", description: "Full 10-finger capacitive surface mapped to polyphonic synth XY pads and studio faders."),

        // Magic Keyboard (w/ Touch ID)
        .init(number: 33, device: .hybrid, category: "Magic Keyboard", title: "Magic Keyboard Global Hotkey Command Hub", description: "Instant zero-latency Carbon hotkeys (⌥Space Pause, ⌥Z Calibrate, ⌥D Drag, ⌥T AirType, ⌥G Game Wheel, ⌥M Cycle) from any app.", liveMode: .seamlessMultiInput),
        .init(number: 34, device: .hybrid, category: "Magic Keyboard", title: "Touch ID Biometric Permission & Profile Lock", description: "Use Magic Keyboard Touch ID for instant Accessibility trust approval and switching between Work & Gaming profiles."),
        .init(number: 35, device: .hybrid, category: "Magic Keyboard", title: "Zero-Reach Modifier + Head Cursor Combos", description: "Hold ⌘, ⇧, or ⌥ with one resting finger while gliding and clicking via AirPods head tracking for effortless multi-select & drag-copy."),

        // Apple TV Siri Remote (Bluetooth HID)
        .init(number: 36, device: .hybrid, category: "Siri Remote", title: "Siri Remote Bluetooth Couch Clickpad", description: "Pair Apple TV Siri Remote (2nd/3rd gen USB-C) directly to macOS over Bluetooth as a sleek aluminum clickwheel media & browser remote!"),
        .init(number: 37, device: .hybrid, category: "Siri Remote", title: "Siri Remote Keynote Presenter Wand", description: "Pocket-sized anodized aluminum presenter: outer ring = Next/Prev slide, center click = Play video, Back button = Blackout screen."),
        .init(number: 38, device: .hybrid, category: "Siri Remote", title: "Siri Remote + AirPods Sofa Browser Combo", description: "Aim cursor across a TV-connected Mac mini with AirPods while clicking, scrolling, and adjusting volume with the Siri Remote clickring."),
        .init(number: 39, device: .hybrid, category: "Siri Remote", title: "Siri Remote Rotary Jog Shuttle", description: "Trace the circular capacitive touch outer ring of the Siri Remote like a classic iPod wheel to scrub Final Cut / YouTube timelines."),

        // Mac Camera & Neural Engine (No Wearables Needed!)
        .init(number: 40, device: .hybrid, category: "Mac Camera", title: "Zero-Wearable Optical Face Air Cursor", description: "Forgot your AirPods? Track nose-tip and head yaw directly via Mac FaceTime HD camera + Apple Vision for backup hands-free aiming."),
        .init(number: 41, device: .hybrid, category: "Mac Camera", title: "Two-Hand Mid-Air Predictive AirType", description: "Type anywhere in mid-air with Vision hand-pose fingertip tracking and Apple NSSpellChecker Bayesian letter magnets.", liveMode: .seamlessMultiInput),
        .init(number: 42, device: .hybrid, category: "Mac Camera", title: "Pinch-in-Air Window Drag & Zoom", description: "Pinch thumb + index finger in front of your Mac camera to grab and move windows or pinch-zoom images like spatial computing."),
        .init(number: 43, device: .hybrid, category: "Mac Camera", title: "Open-Palm Instant Emergency Pause", description: "Raise an open palm toward your Mac camera to freeze Steer cursor output immediately (like a physical stop sign)."),

        // HomePod, Vision & Multi-Mac Continuity
        .init(number: 44, device: .hybrid, category: "HomePod", title: "HomePod Audio Route Awareness Guard", description: "Steer monitors CoreAudio output shifts — if audio jumps to HomePod, Steer warns clearly that macOS pauses AirPods CoreMotion until routed back."),
        .init(number: 45, device: .hybrid, category: "HomePod", title: "HomePod Siri Scene + Mac Workspace Trigger", description: "Say 'Hey Siri, Racing Mode' on HomePod → triggers Shortcut that launches your game and switches Steer to Game Steering Wheel."),
        .init(number: 46, device: .hybrid, category: "Multi-Mac", title: "Mac-to-PC Cross-Platform AirPods UDP Bridge", description: "Use your Mac as a local Wi-Fi IMU gateway to stream AirPods Max 6-DoF telemetry to Steer Companion on Windows or Linux gaming rigs!"),
        .init(number: 47, device: .hybrid, category: "Multi-Mac", title: "Dual-Mac Ultrawide Head-Warp", description: "Pair Universal Control across two Macs with Steer Seamless Multi-Input so glancing left/right glides smoothly between both machines."),
        .init(number: 48, device: .hybrid, category: "Vision / Spatial", title: "Mac Virtual Display Spatial Head-Wheel", description: "When using Mac Virtual Display or external AR glasses, use AirPods Max handheld as a tactile steering wheel or physical scroll dial."),
        .init(number: 49, device: .hybrid, category: "Accessibility", title: "Zero-Fatigue Multi-Modal Ergonomic Desk", description: "Rotate seamlessly between AirPods cursor, Magic Mouse mid-air pad, and Camera AirType to eliminate repetitive wrist strain."),
        .init(number: 50, device: .hybrid, category: "Hardware Honesty", title: "AirTag Hardware Limit Note (No IMU!)", description: "Honest engineering note: AirTag contains a U1 UWB chip + tiny movement chime accelerometer locked inside Find My firmware — it cannot stream IMU or cursor data over Bluetooth.")
    ]
}
