/** Currency/number formatting driven by Config.NumberAndDateFormat + Config.Currency. */
export function makeFormatters(format) {
  const locale = (format && format.locale) || "en-US"
  const currency = (format && format.currency) || "USD"

  let money
  try {
    money = new Intl.NumberFormat(locale, {
      style: "currency",
      currency,
      maximumFractionDigits: 0,
    })
  } catch {
    money = { format: (n) => `$${Math.round(n).toLocaleString()}` }
  }

  return {
    money: (n) => money.format(n || 0),
    number: (n) => (n || 0).toLocaleString(locale),
    dateTime: (unixMs) => new Date(unixMs).toLocaleString(locale, { dateStyle: "medium", timeStyle: "short" }),
  }
}

/** "Apex GT" -> "AG" for the thumbnail placeholder. */
export function initials(name) {
  return (name || "?")
    .split(" ")
    .map((w) => w[0])
    .join("")
    .slice(0, 2)
    .toUpperCase()
}

/** Locale table lookup with graceful fallback to the key itself. */
export function makeT(locale) {
  return (key, value) => {
    let str = (locale && locale[key]) || key
    if (value !== undefined) str = str.replace("%{value}", String(value))
    return str
  }
}
