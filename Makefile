.PHONY: build run demo test snapshots
build:
	./Packaging/build.sh

run: build
	open "dist/Barbodak’s Migration Tool.app"

demo: build
	open -n "dist/Barbodak’s Migration Tool.app" --args --demo

test:
	swift test

snapshots:
	swift run BarbodakMigrationTool --demo --snapshots
