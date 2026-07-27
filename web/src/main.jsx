import React from "react"
import ReactDOM from "react-dom/client"
import App from "./App"
import { initUiScale } from "./lib/scale"
import "./index.css"

// Must run before the first paint so panels are never laid out at 1:1 and
// then snapped to the real scale a frame later.
initUiScale()

ReactDOM.createRoot(document.getElementById("root")).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>
)
