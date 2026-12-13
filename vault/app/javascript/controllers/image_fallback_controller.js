import { Controller } from "@hotwired/stimulus"

// Shows a placeholder in place of an image that cannot be loaded
export default class extends Controller {
  static values = { src: { type: String, default: "/card_placeholder.webp" } }

  connect() {
    // The image may have failed before this controller was loaded
    if (this.element.complete && this.element.naturalWidth === 0) this.show()
  }

  show() {
    if (!this.element.src.endsWith(this.srcValue)) this.element.src = this.srcValue
  }
}
