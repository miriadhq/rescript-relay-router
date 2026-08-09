open RescriptRelayRouterTestUtils.Vitest

module P = RescriptRelayRouterCli__Parser
module U = RescriptRelayRouterCli__Utils
module Bindings = RescriptRelayRouterCli__Bindings

describe("ReactRouter modifications", () => {
  test("enumeration-via-regex matching works", _t => {
    let mockRoute = `[{
      "name": "Organization",
      "path": "/o/:slug/member/:status(online|offline|idle)"
    }]`

    // Should match via regexp
    mockRoute
    ->TestUtils.testMatchLocation("/o/test/member/online")
    ->Option.getOr([])
    ->Array.length
    ->expect
    ->Expect.toBe(1)

    // Is not in enumeration, should not match
    mockRoute
    ->TestUtils.testMatchLocation("/o/test/member/something")
    ->Option.getOr([])
    ->Array.length
    ->expect
    ->Expect.toBe(0)
  })

  test("generating URL:s work with enumerations", _t => {
    "/o/:slug/member/:status(online|offline|idle)"
    ->RelayRouter.Bindings.generatePath(
      Dict.fromArray([("slug", "some-slug"), ("status", "online")]),
    )
    ->expect
    ->Expect.toBe("/o/some-slug/member/online")
  })
})

describe("splat matching round-trips", () => {
  test("a rest value survives URL generation and matching unchanged", _t => {
    [
      "a/b/c",
      "getting started/part one",
      "100%/done",
      "café/menu",
      "a+b/c&d",
    ]->Array.forEach(rest => {
      // Arrange
      let url =
        "/docs/*"->RelayRouter.Bindings.generatePath(
          Dict.fromArray([("*", RelayRouter.Splat.encode(rest))]),
        )

      // Act
      let matchedRest =
        RelayRouter.Internal.matchPath("/docs/*", url)
        ->Option.map(({params}) => params->Dict.get("*")->Option.getOr("<no splat param>"))
        ->Option.getOr("<no match>")

      // Assert
      matchedRest->expect->Expect.toBe(rest)
    })
  })

  test("an absent rest value trims the trailing splat segment", _t => {
    // Act
    let url = "/docs/*"->RelayRouter.Bindings.generatePath(Dict.make())

    // Assert
    url->expect->Expect.toBe("/docs")
  })

  test("the empty remainder matches with an empty splat param", _t => {
    // Act
    let matchedRest =
      RelayRouter.Internal.matchPath("/docs/*", "/docs")
      ->Option.map(({params}) => params->Dict.get("*")->Option.getOr("<no splat param>"))
      ->Option.getOr("<no match>")

    // Assert
    matchedRest->expect->Expect.toBe("")
  })

  test("an ordinary param and a splat compose in one pattern", _t => {
    // Arrange
    let url =
      "/docs/:section/*"->RelayRouter.Bindings.generatePath(
        Dict.fromArray([
          ("section", "user guide"->encodeURIComponent),
          ("*", RelayRouter.Splat.encode("part one/intro")),
        ]),
      )

    // Act
    let matched = RelayRouter.Internal.matchPath("/docs/:section/*", url)

    // Assert
    url->expect->Expect.toBe("/docs/user%20guide/part%20one/intro")
    
    matched
    ->Option.map(({params}) => params->Dict.get("section")->Option.getOr("<none>"))
    ->Option.getOr("<no match>")
    ->expect
    ->Expect.toBe("user guide")
    
    matched
    ->Option.map(({params}) => params->Dict.get("*")->Option.getOr("<none>"))
    ->Option.getOr("<no match>")
    ->expect
    ->Expect.toBe("part one/intro")
  })
})
