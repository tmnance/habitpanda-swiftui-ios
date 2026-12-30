# HabitPanda

HabitPanda is a simple iOS app built using SwiftUI that helps you track your daily habits. This app was built as a project for learning SwiftUI and iOS development.

## Requirements

- Xcode 27 or later
- iOS 27 or later, on iPhone
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

## Getting Started

To install and run the app, follow these steps:

1. Clone this repository onto your local machine:

	git clone https://github.com/tmnance/habitpanda-swiftui-ios.git

2. Run `make open`. It generates `HabitPandaSwiftUI.xcodeproj` from `project.yml` and opens it in Xcode. The project file isn't checked in: change `project.yml` and run `make project` instead of editing it.
3. Build and run the app, or run `make run` to build and launch it in the simulator. `make help` lists the other commands.

## Features

HabitPanda has the following features:

- Add, edit, and delete habits.
- Track your progress for each habit.
- Set up optional reminders for these habits.
- Let a habit check itself in from the workouts or steps in Apple Health.
- Set a habit aside, and bring it back later with its history.
- See your progress over time.

## License

HabitPanda is released under the MIT License Copyright (c) 2023.

See the [LICENSE](LICENSE) for information on the history of this software, terms & conditions for usage, and a DISCLAIMER OF ALL WARRANTIES.

All trademarks referenced herein are property of their respective holders.
