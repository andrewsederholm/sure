import { Controller } from "@hotwired/stimulus";

// Connects to data-controller="row-expander", on the element that reveals a
// table row belonging to another row: the per-account positions under a
// consolidated holding on the portfolio page, and the expandable month rows on
// the forecast page. A <details> element cannot live inside a <table>, so the
// trigger names its detail row through aria-controls, toggles that row's
// `hidden` attribute and mirrors the state in aria-expanded. Nothing is
// persisted.
//
// The expander chevron is the element that rotates, never the trigger itself:
// on the portfolio page the trigger *is* the icon-only button, so rotating the
// trigger is correct there, but on the forecast page the trigger is a full-width
// header row — rotating it would spin the whole row (label + money columns)
// vertical. When the trigger has a descendant marked as the chevron, rotate that
// instead; otherwise fall back to rotating the trigger.
export default class extends Controller {
  toggle() {
    const row = document.getElementById(
      this.element.getAttribute("aria-controls"),
    );
    if (!row) return;

    const willExpand = row.hidden;
    row.hidden = !willExpand;
    this.element.setAttribute("aria-expanded", String(willExpand));

    const rotating =
      this.element.querySelector("[data-row-expander-chevron]") ||
      this.element;
    rotating.classList.toggle("rotate-90", willExpand);
  }
}
