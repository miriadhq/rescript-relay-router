open RescriptRelayRouterTestUtils
open Vitest

describe("splat route links", () => {
  test("makeLink percent-encodes each rest segment", _t => {
    expect(Routes.Root.Docs.Route.makeLink(~rest="getting started/part one"))->Expect.toBe(
      "/docs/getting%20started/part%20one",
    )
  })

  test("makeLink without a rest value trims the splat segment", _t => {
    expect(Routes.Root.Docs.Route.makeLink())->Expect.toBe("/docs")
  })
})

describe("splat route parsing", () => {
  test("parseRoute decodes the rest value", _t => {
    let pathParams =
      Routes.Root.Docs.Route.parseRoute("/docs/getting%20started/part%20one")->Option.getOrThrow

    expect(pathParams.rest)->Expect.toBe("getting started/part one")
  })

  test("parseRoute yields an empty rest for the bare route", _t => {
    let pathParams = Routes.Root.Docs.Route.parseRoute("/docs")->Option.getOrThrow

    expect(pathParams.rest)->Expect.toBe("")
  })
})

describe("splat route round-trips", () => {
  test("a rest value survives makeLink and parseRoute unchanged", _t => {
    ["a/b/c", "100%/done", "café/menu", "a+b/c&d"]->Array.forEach(
      rest => {
        let pathParams =
          Routes.Root.Docs.Route.makeLink(~rest)
          ->Routes.Root.Docs.Route.parseRoute
          ->Option.getOrThrow

        expect(pathParams.rest)->Expect.toBe(rest)
      },
    )
  })
})
