open RescriptRelayRouterCli__Types
open RescriptRelayRouterTestUtils.Vitest
module P = RescriptRelayRouterCli__Parser
module Bindings = RescriptRelayRouterCli__Bindings

let parseRouteStructure = mockContent =>
  P.readRouteStructure(
    ~config={
      generatedPath: "",
      routesFolderPath: "",
      rescriptLibFolderPath: "",
    },
    ~getRouteFileContents=_ => Ok(mockContent),
  )

let makeMockParserCtx = (
  ~content,
  ~routeFileName="routes.json",
  ~routeFiles=Dict.make(),
): P.currentFileContext => {
  let lineLookup = Bindings.LinesAndColumns.make(content)

  {
    routeFileName,
    lineLookup,
    addDecodeError: (~loc as _, ~message as _) => {
      ()
    },
    getRouteFile: (~fileName, ~parentContext as _) =>
      switch routeFiles->Dict.get(fileName) {
      | None => Error("Route file not mocked.")
      | Some(rawText) => Ok({content: [], fileName, rawText})
      },
  }
}

// Serializes a full parse outcome into a plain, comparable shape, so tests can
// state their complete expected outcome (diagnostics + decoded routes) as one
// literal. Splat params are tagged "splat:" to keep the variant visible.
type rec simpleRoute = {
  name: string,
  params: array<string>,
  children: array<simpleRoute>,
}

type simpleOutcome = {
  errors: array<string>,
  routes: array<simpleRoute>,
}

let rec simplifyChild = (child: routeChild): simpleRoute =>
  switch child {
  | Include({content}) => {
      name: "<include>",
      params: [],
      children: content->Array.map(simplifyChild),
    }
  | RouteEntry({name, pathParams, children}) => {
      name: name->RouteName.getRouteName,
      params: pathParams->Array.map(p =>
        switch p {
        | SplatParam({text}) => "splat:" ++ text.text
        | PathParam({text})
        | PathParamWithMatchBranches({text}) =>
          text.text
        },
      ),
      children: children->Option.getOr([])->Array.map(simplifyChild),
    }
  }

let simplify = ({errors, result}: routeStructure): simpleOutcome => {
  errors: errors->Array.map(error => error.message),
  routes: result->Array.map(simplifyChild),
}

describe("Parsing", () => {
  test("path params are inherited from parent routes", _t => {
    let mockContent = `[
    {
        "name": "Organization",
        "path": "/o/:slug",
        "children": [
            {
                "name": "Member",
                "path": "member/:memberId"
            }
        ]
    }
]`
    let ctx = makeMockParserCtx(~content=mockContent)
    let parentContext = P.emptyParentCtx(~routesByName=Dict.make())

    let parsed =
      mockContent
      ->JsoncParser.parse([])
      ->Option.flatMap(node => node->P.ReScriptTransformer.transformNode(~ctx))

    let routes = parsed->P.Decode.decode(~ctx, ~parentContext)

    suite->assertions(2)

    switch routes {
    | [
        RouteEntry({
          pathParams: pathParamsParent,
          children: Some([RouteEntry({pathParams: pathParamsChild})]),
        }),
      ] =>
      expect(
        pathParamsParent->Array.map(
          p =>
            switch p {
            | SplatParam({text}) => "splat:" ++ text.text
            | PathParam({text})
            | PathParamWithMatchBranches({text}) =>
              text.text
            },
        ),
      )->Expect.toEqual(["slug"])

      expect(
        pathParamsChild->Array.map(
          p =>
            switch p {
            | SplatParam({text}) => "splat:" ++ text.text
            | PathParam({text})
            | PathParamWithMatchBranches({text}) =>
              text.text
            },
        ),
      )->Expect.toEqual(["memberId", "slug"])
    | _ => ()
    }
  })

  test("a trailing * produces a splat path param", _t => {
    expect(
      parseRouteStructure(`[
        {
          "name": "Docs",
          "path": "docs/*"
        }
      ]`)->simplify,
    )->Expect.toEqual({
      errors: [],
      routes: [{name: "Docs", params: ["splat:*"], children: []}],
    })
  })

  test("reports a splat that is not the final path segment", _t => {
    expect(
      parseRouteStructure(`[
        {
          "name": "Docs",
          "path": "docs/*/details"
        }
      ]`)->simplify,
    )->Expect.toEqual({
      errors: [`A splat (*) must be the final segment of the path.`],
      routes: [{name: "Docs", params: [], children: []}],
    })
  })

  test("reports a double splat, keeping only the final one", _t => {
    expect(
      parseRouteStructure(`[
        {
          "name": "Docs",
          "path": "docs/*/*"
        }
      ]`)->simplify,
    )->Expect.toEqual({
      errors: [`A splat (*) must be the final segment of the path.`],
      routes: [{name: "Docs", params: ["splat:*"], children: []}],
    })
  })

  test("reports a path param named rest on a splat route", _t => {
    expect(
      parseRouteStructure(`[
        {
          "name": "Docs",
          "path": "docs/:rest/*"
        }
      ]`)->simplify,
    )->Expect.toEqual({
      errors: [`Path parameter "rest" is reserved on routes with a splat (*).`],
      routes: [{name: "Docs", params: ["rest"], children: []}],
    })
  })

  test("reports a splat below a parent that declares a rest param", _t => {
    expect(
      parseRouteStructure(`[
        {
          "name": "Org",
          "path": "o/:rest",
          "children": [
            {
              "name": "Files",
              "path": "files/*"
            }
          ]
        }
      ]`)->simplify,
    )->Expect.toEqual({
      errors: [`Path parameter "rest" is reserved on routes with a splat (*).`],
      routes: [
        {
          name: "Org",
          params: ["rest"],
          children: [{name: "Files", params: ["rest"], children: []}],
        },
      ],
    })
  })

  test("reports a splat glued to other characters in a segment", _t => {
    expect(
      parseRouteStructure(`[
        {
          "name": "Docs",
          "path": "docs/foo*"
        }
      ]`)->simplify,
    )->Expect.toEqual({
      errors: [`A splat (*) must be its own path segment.`],
      routes: [{name: "Docs", params: [], children: []}],
    })
  })

  test("reports children on a splat route", _t => {
    expect(
      parseRouteStructure(`[
        {
          "name": "Docs",
          "path": "docs/*",
          "children": [
            {
              "name": "Details",
              "path": "details"
            }
          ]
        }
      ]`)->simplify,
    )->Expect.toEqual({
      errors: [
        `A route with a splat (*) in its path cannot have children, because the splat already matches the rest of the URL.`,
      ],
      routes: [
        {
          name: "Docs",
          params: ["splat:*"],
          children: [{name: "Details", params: ["splat:*"], children: []}],
        },
      ],
    })
  })

  test("still decodes params of children below a splat route (error recovery)", _t => {
    expect(
      parseRouteStructure(`[
        {
          "name": "Docs",
          "path": "docs/*",
          "children": [
            {
              "name": "Details",
              "path": "details/:detailId"
            }
          ]
        }
      ]`)->simplify,
    )->Expect.toEqual({
      errors: [
        `A route with a splat (*) in its path cannot have children, because the splat already matches the rest of the URL.`,
      ],
      routes: [
        {
          name: "Docs",
          params: ["splat:*"],
          children: [{name: "Details", params: ["detailId", "splat:*"], children: []}],
        },
      ],
    })
  })

  test("parses route slots and descendant outlets", _t => {
    let {errors, result} = parseRouteStructure(`[
      {
        "name": "Shell",
        "path": "/",
        "slots": [{ "name": "Overlay" }],
        "children": [
          {
            "name": "Preferences",
            "path": "preferences",
            "children": [
              {
                "name": "Account",
                "path": "account",
                "outlet": "Overlay"
              }
            ]
          }
        ]
      }
    ]`)

    suite->assertions(3)
    expect(errors)->Expect.Array.toHaveLength(0)
    switch result {
    | [
        RouteEntry({
          slots,
          children: Some([RouteEntry({children: Some([RouteEntry({outlet: Some(outlet)})])})]),
        }),
      ] =>
      expect(slots->Array.map(slot => slot.name.text))->Expect.toEqual(["Overlay"])
      expect(outlet.text)->Expect.toBe("Overlay")
    | _ => ()
    }
  })

  test("allows entrypoint on top-level routes", _t => {
    let {errors, result} = parseRouteStructure(`[
      {
        "name": "Admin",
        "path": "/admin",
        "entrypoint": true
      }
    ]`)

    suite->assertions(2)
    expect(errors)->Expect.Array.toHaveLength(0)
    switch result {
    | [RouteEntry({entrypoint})] => expect(entrypoint)->Expect.toBe(true)
    | _ => ()
    }
  })

  test("reports outlets without ancestor slot declarations", _t => {
    let {errors} = parseRouteStructure(`[
      {
        "name": "Root",
        "path": "/",
        "children": [
          {
            "name": "Preferences",
            "path": "preferences",
            "outlet": "Overlay"
          }
        ]
      }
    ]`)

    expect(
      errors->Array.map(error => error.message),
    )->Expect.Array.toContain(`Outlet "Overlay" does not match a slot declared by an ancestor route.`)
  })

  test("reports entrypoint on nested routes", _t => {
    let {errors} = parseRouteStructure(`[
      {
        "name": "Root",
        "path": "/",
        "children": [
          {
            "name": "Settings",
            "path": "settings",
            "entrypoint": true
          }
        ]
      }
    ]`)

    expect(
      errors->Array.map(error => error.message),
    )->Expect.Array.toContain(`"entrypoint" can only be used on top-level routes.`)
  })

  test("reports non-boolean entrypoint values", _t => {
    let {errors} = parseRouteStructure(`[
      {
        "name": "Admin",
        "path": "/admin",
        "entrypoint": "true"
      }
    ]`)

    expect(
      errors->Array.map(error => error.message),
    )->Expect.Array.toContain(`"entrypoint" needs to be a boolean. Found string("true").`)
  })

  test("reports top-level route names that shadow the router runtime module", _t => {
    let {errors} = parseRouteStructure(`[
      {
        "name": "RelayRouter",
        "path": "/router"
      }
    ]`)

    expect(
      errors->Array.map(error => error.message),
    )->Expect.Array.toContain(`"RelayRouter" cannot be used as a top-level route name because it would shadow the router runtime module in generated route declarations.`)
  })
})
