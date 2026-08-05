open RescriptRelayRouterTestUtils.Vitest

open RelayRouter__Internal

let check = (cases: array<(string, Path.t)>) =>
  cases->Array.forEach(((link, expected)) => {
    expect((link, link->Path.fromString))->Expect.toStrictEqual((link, expected))
    // Path.fromString is a lossless decomposition.
    expect(expected.pathname ++ expected.search ++ expected.hash)->Expect.toBe(link)
  })

describe("Path.fromString", () => {
  test("splits a link into pathname, search and hash", _t =>
    check([
      ("/todos", {pathname: "/todos", search: "", hash: ""}),
      ("/", {pathname: "/", search: "", hash: ""}),
      ("/todos?statuses=completed", {pathname: "/todos", search: "?statuses=completed", hash: ""}),
      ("/todos#section", {pathname: "/todos", search: "", hash: "#section"}),
      ("/todos?a=1#section", {pathname: "/todos", search: "?a=1", hash: "#section"}),
    ])
  )

  test("a question mark after the fragment delimiter belongs to the fragment", _t =>
    check([
      ("/todos#section?a=1", {pathname: "/todos", search: "", hash: "#section?a=1"}),
      ("/todos?a=1?b=2", {pathname: "/todos", search: "?a=1?b=2", hash: ""}),
      ("/todos#one#two", {pathname: "/todos", search: "", hash: "#one#two"}),
      ("/todos?a=1#one?two#three", {pathname: "/todos", search: "?a=1", hash: "#one?two#three"}),
    ])
  )

  test("keeps encoded delimiters as data", _t =>
    check([
      ("/other/acme%23section", {pathname: "/other/acme%23section", search: "", hash: ""}),
      ("/other/acme%3Fquery", {pathname: "/other/acme%3Fquery", search: "", hash: ""}),
      ("/todos?byValue=a%23b%3Fc", {pathname: "/todos", search: "?byValue=a%23b%3Fc", hash: ""}),
    ])
  )

  test("handles degenerate links", _t =>
    check([
      ("", {pathname: "", search: "", hash: ""}),
      ("?a=1", {pathname: "", search: "?a=1", hash: ""}),
      ("#section", {pathname: "", search: "", hash: "#section"}),
      ("/todos?", {pathname: "/todos", search: "?", hash: ""}),
      ("/todos#", {pathname: "/todos", search: "", hash: "#"}),
    ])
  )
})
