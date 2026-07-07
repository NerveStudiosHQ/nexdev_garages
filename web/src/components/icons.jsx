import React from "react"

const base = {
  viewBox: "0 0 24 24",
  fill: "none",
  stroke: "currentColor",
  strokeWidth: 2,
  strokeLinecap: "round",
  strokeLinejoin: "round",
  "aria-hidden": true,
}

export function Icon({ name, className = "w-4 h-4", strokeWidth = 2 }) {
  const props = { ...base, className, strokeWidth }

  switch (name) {
    case "search":
      return (
        <svg {...props}>
          <circle cx="11" cy="11" r="7" />
          <path d="M20 20l-3.5-3.5" />
        </svg>
      )
    case "close":
      return (
        <svg {...props}>
          <path d="M6 6l12 12M18 6L6 18" />
        </svg>
      )
    case "garage":
      return (
        <svg {...props}>
          <path d="M4 10l8-6 8 6" />
          <path d="M5 10v9h14v-9" />
          <path d="M10 19v-5h4v5" />
        </svg>
      )
    case "home":
      return (
        <svg {...props}>
          <path d="M4 10.5L12 4l8 6.5" />
          <path d="M6 10v10h12V10" />
        </svg>
      )
    case "warning":
      return (
        <svg {...props}>
          <path d="M12 4l9 16H3L12 4z" />
          <path d="M12 10v4" />
          <path d="M12 18h.01" />
        </svg>
      )
    case "chevron-down":
      return (
        <svg {...props}>
          <path d="M6 9l6 6 6-6" />
        </svg>
      )
    case "check":
      return (
        <svg {...props}>
          <path d="M5 12l5 5L19 7" />
        </svg>
      )
    case "plus":
      return (
        <svg {...props}>
          <path d="M12 5v14M5 12h14" />
        </svg>
      )
    case "arrow-enter":
      return (
        <svg {...props}>
          <path d="M14 5h5v5" />
          <path d="M10 14L19 5" />
          <path d="M19 12v7H5V5h7" />
        </svg>
      )
    case "settings":
      return (
        <svg {...props}>
          <circle cx="12" cy="12" r="3" />
          <path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4" />
        </svg>
      )
    case "car":
      return (
        <svg {...props}>
          <path d="M5 17h14" />
          <path d="M6 17l1.2-4.5h9.6L18 17" />
          <path d="M7.5 12.5L9 8h6l1.5 4.5" />
          <circle cx="7.5" cy="17" r="1.5" />
          <circle cx="16.5" cy="17" r="1.5" />
        </svg>
      )
    case "map-pin":
      return (
        <svg {...props}>
          <path d="M12 21s7-4.5 7-11a7 7 0 10-14 0c0 6.5 7 11 7 11z" />
          <circle cx="12" cy="10" r="2.5" />
        </svg>
      )
    case "fuel":
      return (
        <svg {...props}>
          <path d="M3 21h10" />
          <path d="M5 21V9a2 2 0 012-2h4a2 2 0 012 2v12" />
          <path d="M7.5 13h3" />
          <path d="M13 11.5H14l3.5 4.5V21h-3V11.5z" />
          <path d="M16.5 11.5V9a1 1 0 011-1h.5" />
        </svg>
      )
    case "engine":
      return (
        <svg {...props}>
          <path d="M6.5 16.5a5.5 5.5 0 0111 0" />
          <path d="M12 16.5V9.5" />
          <path d="M12 16.5l3.25 2" />
          <circle cx="12" cy="16.5" r="1.25" fill="currentColor" stroke="none" />
          <path d="M9 7.5h6" />
          <path d="M10 7.5V6M14 7.5V6" />
        </svg>
      )
    case "body":
      return (
        <svg {...props}>
          <path d="M4 17h16" />
          <path d="M6.5 17L8.2 12h7.6L17.5 17" />
          <path d="M9 12V10.5a1 1 0 011-1h4a1 1 0 011 1V12" />
          <path d="M9.5 14.5h1.5M13 14.5h1.5" />
          <circle cx="8" cy="17" r="1.25" />
          <circle cx="16" cy="17" r="1.25" />
        </svg>
      )
    case "wrench":
      return (
        <svg {...props}>
          <path d="M14.7 6.3a1 1 0 000 1.4l1.6 1.6a1 1 0 001.4 0l3.77-3.77a6 6 0 01-8.48 8.48l-6.18 6.18a2.12 2.12 0 01-3-3l6.18-6.18a6 6 0 018.48-8.48l-3.77 3.77z" />
        </svg>
      )
    default:
      return (
        <svg {...props}>
          <rect x="4" y="4" width="16" height="16" rx="2" />
        </svg>
      )
  }
}
