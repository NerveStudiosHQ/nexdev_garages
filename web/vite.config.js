import { defineConfig } from "vite"
import react from "@vitejs/plugin-react"

// FiveM NUI is served from nui://<resource>/web/dist/ — relative base is required.
// Build target chrome103 keeps output compatible with FiveM's CEF build.
export default defineConfig({
  plugins: [react()],
  base: "./",
  build: {
    target: "chrome103",
    outDir: "dist",
    assetsDir: "assets",
    cssTarget: "chrome103",
  },
})
