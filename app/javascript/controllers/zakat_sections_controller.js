import { Controller } from "@hotwired/stimulus";

// My Assets: picking a category on the left shows only that category's card
// (opened); "All Assets" shows every category that has accounts.
export default class extends Controller {
  static targets = ["tab", "section", "heading", "empty"];

  show(event) {
    const key = event.currentTarget.dataset.key;
    this.tabTargets.forEach((tab) => {
      tab.setAttribute("aria-current", tab.dataset.key === key);
    });
    this.headingTarget.textContent = event.currentTarget
      .querySelector("span")
      .textContent.trim();

    let shown = 0;
    this.sectionTargets.forEach((section) => {
      const visible =
        key === "all"
          ? section.dataset.hasRows === "true"
          : section.dataset.key === key;
      section.hidden = !visible;
      if (visible && key !== "all") section.open = true;
      if (visible && section.dataset.hasRows === "true") shown++;
    });
    this.emptyTarget.hidden = shown > 0;
  }
}
