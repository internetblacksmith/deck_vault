import { Controller } from "@hotwired/stimulus"

// The "Mark all as placed" button of a binder: removes every NEW badge of the
// binder without loading the page again, so the open spread stays open.
export default class extends Controller {
  static targets = ["form", "status"]

  async clear(event) {
    event.preventDefault()

    const button = this.formTarget.querySelector("button")
    const count = button.dataset.placementCount
    const question = `Mark all ${count} new cards as placed in the binder?\n\n` +
      "This only removes the NEW badges. Your cards and their quantities stay as they are."
    if (!window.confirm(question)) return

    button.disabled = true

    try {
      const response = await fetch(this.formTarget.action, {
        method: "DELETE",
        headers: {
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || "",
          "Accept": "application/json"
        }
      })
      if (!response.ok) throw new Error(`status ${response.status}`)

      const { cleared } = await response.json()
      this.removeBadges()
      this.formTarget.hidden = true
      this.say(`${cleared} ${cleared === 1 ? "card" : "cards"} marked as placed. The NEW badges are gone.`)
    } catch (error) {
      console.error("Error marking the cards as placed:", error)
      button.disabled = false
      this.say("The cards were not marked as placed. Try again.", true)
    }
  }

  // The badges on the cards, and the counts on the page tabs and binder buttons
  removeBadges() {
    document.querySelectorAll('[data-binder-card-needs-placement-value="true"]').forEach(card => {
      card.setAttribute("data-binder-card-needs-placement-value", "false")
    })
    document.querySelectorAll('[data-binder-card-target="newBadge"], [data-new-count]').forEach(mark => mark.remove())
  }

  say(message, failed = false) {
    this.statusTarget.textContent = message
    this.statusTarget.style.color = failed ? "var(--color-wax-300)" : ""
  }
}
