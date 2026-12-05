import { Controller } from "@hotwired/stimulus";

// Filters the "My Assets" rows as the user types: a row stays when every word
// of the query appears in its data-search text. A group with no visible row is
// hidden, and a message shows when nothing matches.
export default class extends Controller {
  static targets = ["input", "row", "group", "empty"];

  filter() {
    const words = this.inputTarget.value
      .toLowerCase()
      .trim()
      .split(/\s+/)
      .filter(Boolean);

    this.rowTargets.forEach((row) => {
      const text = row.dataset.search || "";
      row.hidden = !words.every((word) => text.includes(word));
    });

    let anyVisible = false;
    this.groupTargets.forEach((group) => {
      const rows = this.rowTargets.filter((row) => group.contains(row));
      const visible = rows.some((row) => !row.hidden);
      // Groups without rows (an empty section) stay as they are when not searching.
      group.hidden = words.length > 0 && !visible;
      anyVisible ||= visible;
    });

    if (this.hasEmptyTarget) {
      this.emptyTarget.hidden = words.length === 0 || anyVisible;
      this.emptyTarget.classList.toggle("hidden", this.emptyTarget.hidden);
    }
  }
}
