import { Controller } from "@hotwired/stimulus";

// The gold and silver weighing guide: a native <dialog> with one slide at a
// time, Back and Next buttons, and dots showing where the user is.
export default class extends Controller {
  static targets = ["dialog", "slide", "dot", "prev", "next"];

  open() {
    this.index = 0;
    this.render();
    this.dialogTarget.showModal();
  }

  close() {
    this.dialogTarget.close();
  }

  next() {
    if (this.index >= this.slideTargets.length - 1) {
      this.close();
      return;
    }
    this.index += 1;
    this.render();
  }

  prev() {
    if (this.index === 0) return;
    this.index -= 1;
    this.render();
  }

  render() {
    const last = this.slideTargets.length - 1;
    this.slideTargets.forEach((slide, i) => {
      slide.hidden = i !== this.index;
    });
    this.dotTargets.forEach((dot, i) => {
      dot.classList.toggle("bg-success", i === this.index);
      dot.classList.toggle("bg-gray-300", i !== this.index);
    });
    this.prevTarget.disabled = this.index === 0;
    this.nextTarget.textContent =
      this.index === last
        ? this.nextTarget.dataset.doneLabel
        : this.nextTarget.dataset.nextLabel;
  }
}
