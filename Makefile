.PHONY: setup project open test lint

setup:            ## Install the command-line tools (needs Homebrew)
	brew install xcodegen swiftlint

project:          ## Generate Lectern.xcodeproj from project.yml
	xcodegen generate

open: project     ## Generate and open in Xcode
	open Lectern.xcodeproj

test:             ## Run the core logic tests
	swift test --package-path Packages/PlayerCore

lint:
	swiftlint --strict
