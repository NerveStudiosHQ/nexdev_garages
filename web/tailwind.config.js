/** @type {import('tailwindcss').Config} */
export default {
  content: ["./index.html", "./src/**/*.{js,jsx}"],
  theme: {
    extend: {
      fontFamily: {
        sans: ["'Google Sans Flex'", "'Google Sans'", "system-ui", "sans-serif"],
        mono: ["'Google Sans Code'", "ui-monospace", "monospace"],
      },
      colors: {
        // Config-driven accent (Nex.Config.UI). Defaults to the stock
        // monochrome look via the :root variables in index.css.
        accent: "rgb(var(--nexdev-accent) / <alpha-value>)",
        "accent-text": "rgb(var(--nexdev-accent-text) / <alpha-value>)",

        // ── Solid Mantine dark scale — no alpha washes anywhere ──────────
        // Mirrors the surface ladder documented at the top of index.css so
        // markup can reach a surface without hardcoding a hex.
        ox: {
          void: "#0b0c0d",
          bg: "#141517",
          surface: "#1a1b1e",
          card: "#25262b",
          elevated: "#2c2e33",
          hover: "#2c2e33",
          active: "#373a40",
          border: "#2c2e33",
          "border-soft": "#232428",
          "border-light": "#373a40",
          "border-bright": "#5c5f66",
          dim: "#5c5f66",
          muted: "#909296",
          subtle: "#c1c2c5",
          text: "#c1c2c5",
          bright: "rgb(var(--nexdev-accent) / <alpha-value>)",
          accent: "rgb(var(--nexdev-accent) / <alpha-value>)",
          danger: "#f87171",
          "danger-dim": "#2b1d1f",
          "danger-glow": "#6e3a3e",
          success: "#4ade80",
        },

        // Legacy names kept so nothing that still references them breaks;
        // they now resolve to the layered surfaces instead of near-black.
        panel: "#1a1b1e",
        modal: "#1a1b1e",
        thumb: "#0b0c0d",
      },
      borderRadius: {
        ox: "9px",
        "ox-lg": "14px",
        "ox-sm": "7px",
      },
      boxShadow: {
        panel:
          "0 0 0 1px rgba(0,0,0,0.5), 0 24px 60px -14px rgba(0,0,0,0.8), 0 4px 14px rgba(0,0,0,0.38)",
        modal:
          "0 0 0 1px rgba(0,0,0,0.55), 0 30px 70px -14px rgba(0,0,0,0.82), inset 0 1px 0 rgba(255,255,255,0.05)",
        card: "0 1px 2px rgba(0,0,0,0.35), inset 0 1px 0 rgba(255,255,255,0.035)",
        "glow-accent": "0 0 0 3px rgb(var(--nexdev-accent) / 0.14)",
        "glow-danger": "0 0 0 3px rgba(239,68,68,0.16)",
        inset: "inset 0 1px 3px rgba(0,0,0,0.45)",
      },
      animation: {
        "fade-in": "fade-in 0.18s ease-out forwards",
        "fade-out": "fade-out 0.18s ease-in forwards",
        "slide-up": "slide-up 0.25s ease-out",
        "scale-in": "scale-in 0.2s ease-out",
        // List-item entrance. `both` fill so a staggered item stays hidden
        // during its delay instead of flashing in at full opacity first.
        rise: "rise 0.28s cubic-bezier(0.16, 1, 0.3, 1) both",
        // Dialog entrance.
        "pop-in": "pop-in 0.18s cubic-bezier(0.16, 1, 0.3, 1) both",
        // Opacity-only pulse so CEF never re-rasterizes the layer.
        "glow-pulse": "glow-pulse 1.8s ease-in-out infinite",
      },
      keyframes: {
        "fade-in": { from: { opacity: 0 }, to: { opacity: 1 } },
        "fade-out": { from: { opacity: 1 }, to: { opacity: 0 } },
        "slide-up": {
          from: { opacity: 0, transform: "translateY(6px)" },
          to: { opacity: 1, transform: "translateY(0)" },
        },
        "scale-in": {
          from: { opacity: 0, transform: "scale(0.97)" },
          to: { opacity: 1, transform: "scale(1)" },
        },
        "glow-pulse": { "0%, 100%": { opacity: 1 }, "50%": { opacity: 0.45 } },
        rise: {
          from: { opacity: 0, transform: "translateY(10px)" },
          to: { opacity: 1, transform: "none" },
        },
        "pop-in": {
          from: { opacity: 0, transform: "scale(0.97) translateY(6px)" },
          to: { opacity: 1, transform: "none" },
        },
      },
      transitionTimingFunction: {
        "out-expo": "cubic-bezier(0.16, 1, 0.3, 1)",
      },
    },
  },
  plugins: [],
}
