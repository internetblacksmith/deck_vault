import { Controller } from "@hotwired/stimulus"

// Hides the binder cards whose name, number and type do not contain the search text
export default class extends Controller {
  filter() {
    const query = this.element.value.toLowerCase().trim()

    document.querySelectorAll("[data-controller='binder-card']").forEach(card => {
      const fields = [card.dataset.cardName, card.dataset.cardNumber, card.dataset.cardType]
      const matches = query === "" || fields.some(field => (field || "").includes(query))
      card.style.display = matches ? "" : "none"
    })
  }
}
