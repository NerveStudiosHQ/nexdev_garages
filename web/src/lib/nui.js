import { useEffect, useRef } from "react"

export const isBrowser = typeof window.GetParentResourceName !== "function"

const resourceName = isBrowser ? "nexdev_garages" : window.GetParentResourceName()

/** POST a NUI callback to the client script. Resolves with the JSON response. */
export async function fetchNui(event, data = {}, mockResponse = {}) {
  if (isBrowser) {
    console.log(`[nui mock] ${event}`, data)
    return new Promise((resolve) => setTimeout(() => resolve(mockResponse), 150))
  }

  const resp = await fetch(`https://${resourceName}/${event}`, {
    method: "POST",
    headers: { "Content-Type": "application/json; charset=UTF-8" },
    body: JSON.stringify(data),
  })
  return await resp.json()
}

/** Subscribe to SendNUIMessage events ({ action, data }). */
export function useNuiEvent(action, handler) {
  const savedHandler = useRef(handler)
  savedHandler.current = handler

  useEffect(() => {
    const listener = (event) => {
      if (event.data && event.data.action === action) {
        savedHandler.current(event.data.data)
      }
    }
    window.addEventListener("message", listener)
    return () => window.removeEventListener("message", listener)
  }, [action])
}
