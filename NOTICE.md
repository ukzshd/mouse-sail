# Attribution

MouseSail is an independent macOS utility. Its gesture bridge adapts the Dock swipe
and paired scroll event techniques in [Mac Mouse Fix 2.2.6](https://github.com/noah-nuebling/mac-mouse-fix/tree/da81dd641a9409697b247273ecb73013f10cc407/Helper/InputTransformation/Touch)
by Noah Nuebling. The upstream [MIT notice](https://github.com/noah-nuebling/mac-mouse-fix/blob/2.2.6/License)
is included in LICENSE.

The standalone bridge targets macOS 27. It uses a small set of runtime selectors
and does not include the upstream private header collection, the SensibleSideButtons
navigation implementation, the updater, or the upstream application's resources.
