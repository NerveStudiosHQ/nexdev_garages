import React from "react"
import {
  LuSearch,
  LuX,
  LuArrowLeft,
  LuArrowRight,
  LuWarehouse,
  LuHouse,
  LuTriangleAlert,
  LuChevronDown,
  LuCheck,
  LuPlus,
  LuDoorOpen,
  LuSettings,
  LuCar,
  LuCarFront,
  LuMapPin,
  LuFuel,
  LuGauge,
  LuWrench,
  LuStar,
  LuSquare,
} from "react-icons/lu"

/* All UI icons come from react-icons (Lucide set — 24px grid, round stroke,
   matching the panel's line weight). Sized via Tailwind classes at call sites. */
const ICONS = {
  search: LuSearch,
  close: LuX,
  "arrow-left": LuArrowLeft,
  "arrow-right": LuArrowRight,
  garage: LuWarehouse,
  home: LuHouse,
  warning: LuTriangleAlert,
  "chevron-down": LuChevronDown,
  check: LuCheck,
  plus: LuPlus,
  "arrow-enter": LuDoorOpen,
  settings: LuSettings,
  car: LuCar,
  "map-pin": LuMapPin,
  fuel: LuFuel,
  engine: LuGauge,
  body: LuCarFront,
  wrench: LuWrench,
  star: LuStar,
}

export function Icon({ name, className = "w-4 h-4", strokeWidth = 2 }) {
  const Cmp = ICONS[name] || LuSquare
  return <Cmp className={className} strokeWidth={strokeWidth} aria-hidden />
}
