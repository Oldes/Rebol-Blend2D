Rebol [
	purpose: "Specification for the Rebol-Blend2D CI workflow"
]

name: "Rebol-Blend2D CI"
nest: %Rebol-Blend2D.nest
action-checkout: "actions/checkout@v6"
on: [
	push pull_request [branches: [main]]
]
jobs: [
	windows [flags: ""] ;; empty flags not to use the default --msvc
	linux   []
	macos   [arch: [x64 arm64] if-rule: manual]
]
steps: [
	cache  @blend2d  ;-- the key includes the nest's hash, so a version change rebuilds it
	lib    "Static Blend2D library @ARCH@" %cmake-blend2d-@ARCH@
	build  "Rebol Blend2D extension @ARCH@" %blend2d-@OS@-@ARCH@.rebx
	test   [
		%ci-test.r3
		%test/examples.r3
	]
	upload %*.rebx*
]
