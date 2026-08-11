open RescriptRelayRouterTestUtils.Vitest

describe("Splat.encode", () => {
  test("encodes the empty rest path to the empty string", _t => {
    // Act
    let encoded = RelayRouter.Splat.encode("")

    // Assert
    encoded->expect->Expect.toBe("")
  })

  test("keeps segment separators as real slashes", _t => {
    // Act
    let encoded = RelayRouter.Splat.encode("a/b/c")

    // Assert
    encoded->expect->Expect.toBe("a/b/c")
  })

  test("percent-encodes unsafe characters within each segment", _t => {
    // Act
    let encoded = RelayRouter.Splat.encode("getting started/part one")

    // Assert
    encoded->expect->Expect.toBe("getting%20started/part%20one")
  })

  test("removes redundant slashes (leading, doubled, trailing)", _t => {
    // Act
    let encoded = RelayRouter.Splat.encode("/a//b/")

    // Assert
    encoded->expect->Expect.toBe("a/b")
  })

  test("removes single dot segments, as it's redundant information", _t => {
    // Act
    let encoded = RelayRouter.Splat.encode("./a/./b")

    // Assert
    encoded->expect->Expect.toBe("a/b")
  })

  test("removes double dot segments, which would point outside the route", _t => {
    // Act
    let encoded = RelayRouter.Splat.encode("../admin")

    // Assert
    encoded->expect->Expect.toBe("admin")
  })
})
