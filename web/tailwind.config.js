/** @type {import('tailwindcss').Config} */
export default {
  content: ["./index.html", "./src/**/*.{js,jsx}"],
  theme: {
    extend: {
      fontFamily: {
        sans: ["Inter", "system-ui", "sans-serif"],
        mono: ["'JetBrains Mono'", "ui-monospace", "monospace"],
      },
      colors: {
        panel: "#0a0a0b",
        modal: "#0c0c0d",
        thumb: "#101012",
        // Config-driven accent (Nex.Config.UI) — defaults to the stock
        // monochrome look via the :root variables in index.css
        accent: "rgb(var(--nex-accent) / <alpha-value>)",
        "accent-text": "rgb(var(--nex-accent-text) / <alpha-value>)",
      },
    },
  },
  plugins: [],
}
