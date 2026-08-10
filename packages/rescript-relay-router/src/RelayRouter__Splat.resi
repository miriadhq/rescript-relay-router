/** Encodes a rest (splat) path value for URL usage, percent-encoding each
    segment on its own so separators stay real slashes. */
@live
let encode: string => string
