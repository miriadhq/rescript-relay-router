let encode = (rest: string) =>
  rest
  ->String.split("/")
  ->Array.filter(segment => segment != "")
  ->Array.map(encodeURIComponent)
  ->Array.join("/")
