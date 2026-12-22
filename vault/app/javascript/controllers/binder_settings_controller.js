import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["panel", "rows", "columns", "sortField", "sortDirection", "includeSubsets", "pagesPerBinder", "search", "saveButton", "status"]
  static values = { url: String }

  toggle() {
    if (this.hasPanelTarget) {
      const isHidden = this.panelTarget.style.display === "none"
      this.panelTarget.style.display = isHidden ? "block" : "none"
    }
  }

  search() {
    const query = this.searchTarget.value.toLowerCase().trim()
    const cards = document.querySelectorAll("[data-controller='binder-card']")
    
    cards.forEach(card => {
      const name = card.dataset.cardName || ""
      const number = card.dataset.cardNumber || ""
      const type = card.dataset.cardType || ""
      
      const matches = query === "" || 
                      name.includes(query) || 
                      number.includes(query) ||
                      type.includes(query)
      
      // Show/hide the card
      card.style.display = matches ? "" : "none"
    })
    
    // Also hide empty placeholder slots when searching
    const placeholders = document.querySelectorAll("[data-binder-target='spread'] > div > div[style*='dashed']")
    placeholders.forEach(placeholder => {
      placeholder.style.display = query === "" ? "" : "none"
    })
  }

  // Sends every setting at once, when the Save button is pressed
  async save() {
    if (this.hasSaveButtonTarget) this.saveButtonTarget.disabled = true

    const data = new FormData()
    data.append("binder_rows", this.rowsTarget.value)
    data.append("binder_columns", this.columnsTarget.value)
    data.append("binder_sort_field", this.sortFieldTarget.value)
    data.append("binder_sort_direction", this.sortDirectionTarget.value)
    
    // Pages per binder setting
    if (this.hasPagesPerBinderTarget) {
      data.append("binder_pages_per_binder", this.pagesPerBinderTarget.value)
    }
    
    // Include subsets toggle (only if present)
    if (this.hasIncludeSubsetsTarget) {
      data.append("include_subsets", this.includeSubsetsTarget.checked)
    }

    try {
      const response = await fetch(this.urlValue, {
        method: "PATCH",
        headers: {
          "X-CSRF-Token": this.csrfToken(),
          "Accept": "application/json"
        },
        body: data
      })

      if (response.ok) {
        // Reload page to apply new binder settings
        window.location.reload()
      } else {
        this.saveFailed("The settings were not saved. Check the values and try again.")
      }
    } catch (error) {
      console.error("Error saving binder settings:", error)
      this.saveFailed("The settings were not saved: the app could not be reached.")
    }
  }

  saveFailed(message) {
    if (this.hasSaveButtonTarget) this.saveButtonTarget.disabled = false
    if (this.hasStatusTarget) {
      this.statusTarget.textContent = message
      this.statusTarget.style.color = "var(--color-wax-300)"
    }
  }

  csrfToken() {
    return document.querySelector('meta[name="csrf-token"]')?.content || ""
  }
}
