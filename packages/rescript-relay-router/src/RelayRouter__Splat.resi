/** Percent-encodes each segment of a rest (splat) value, so `/` stays a
    separator. Applies a mild normalization, dropping empty and `.`/`..`
    segments, so a link built from it always stays on its own route:
    `encode("/a/../b/")` is `"a/b"`. */
@live
let encode: string => string
