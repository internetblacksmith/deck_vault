import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["spread", "pageIndicator", "prevBtn", "nextBtn", "pageIndicatorDot", "binderTab", "helpModal"]
  static values = { 
    currentSpread: { type: Number, default: 0 },
    totalSpreads: Number,
    cardsPerPage: Number
  }

  connect() {
    this.updateNavigation()

    // The one listener for the arrow keys. It is on the document so the keys
    // work wherever the focus is; a second listener on the binder itself
    // would turn two spreads when the focus is inside it.
    this.boundKeydown = this.globalKeydown.bind(this)
    document.addEventListener("keydown", this.boundKeydown)
  }

  disconnect() {
    // Remove global keyboard listener
    if (this.boundKeydown) {
      document.removeEventListener("keydown", this.boundKeydown)
    }
  }

  // Global keyboard handler - works without focus on binder element
  globalKeydown(event) {
    // Leave the keys to a field the user is typing in or a list they are choosing from
    if ([ "INPUT", "TEXTAREA", "SELECT" ].includes(event.target.tagName)) {
      return
    }

    if (event.key === "ArrowLeft") {
      event.preventDefault()
      this.previousSpread()
    } else if (event.key === "ArrowRight") {
      event.preventDefault()
      this.nextSpread()
    }
  }

  previousSpread() {
    if (this.currentSpreadValue > 0) {
      this.currentSpreadValue--
      this.showCurrentSpread()
    }
  }

  nextSpread() {
    if (this.currentSpreadValue < this.totalSpreadsValue - 1) {
      this.currentSpreadValue++
      this.showCurrentSpread()
    }
  }

  goToSpread(event) {
    const spreadIndex = parseInt(event.currentTarget.dataset.spreadIndex)
    if (spreadIndex >= 0 && spreadIndex < this.totalSpreadsValue) {
      this.currentSpreadValue = spreadIndex
      this.showCurrentSpread()
    }
  }

  showCurrentSpread() {
    // Hide all spreads
    this.spreadTargets.forEach((spread, index) => {
      spread.style.display = index === this.currentSpreadValue ? "flex" : "none"
    })
    this.updateNavigation()
  }

  updateNavigation() {
    // Update page indicator text from spread's data attribute or calculate
    const currentSpread = this.spreadTargets[this.currentSpreadValue]
    if (currentSpread && currentSpread.dataset.spreadLabel) {
      this.pageIndicatorTarget.textContent = currentSpread.dataset.spreadLabel
    } else if (this.currentSpreadValue === 0) {
      this.pageIndicatorTarget.textContent = "Cover"
    } else {
      // Fallback for spreads without explicit labels
      this.pageIndicatorTarget.textContent = `Spread ${this.currentSpreadValue + 1}`
    }

    // Update button states
    this.prevBtnTarget.disabled = this.currentSpreadValue === 0
    this.nextBtnTarget.disabled = this.currentSpreadValue >= this.totalSpreadsValue - 1
    
    // Style disabled buttons
    this.prevBtnTarget.style.opacity = this.prevBtnTarget.disabled ? "0.3" : "1"
    this.nextBtnTarget.style.opacity = this.nextBtnTarget.disabled ? "0.3" : "1"

    // Update page indicator buttons - highlight the current spread's buttons
    if (this.hasPageIndicatorDotTarget) {
      this.pageIndicatorDotTargets.forEach(dot => {
        const dotSpreadIndex = parseInt(dot.dataset.spreadIndex)
        const isActive = dotSpreadIndex === this.currentSpreadValue
        
        // The stylesheet draws the current tabs as part of the open page
        if (isActive) {
          dot.setAttribute("aria-current", "true")
        } else {
          dot.removeAttribute("aria-current")
        }
      })
    }

    this.showCurrentBinder()
  }

  // With several binders, only the page tabs of the binder that is open are
  // shown, and its button is marked. A spread of two covers has no page, so
  // the binder stays the one that was open.
  showCurrentBinder() {
    if (!this.hasBinderTabTarget) return

    const openPage = this.pageIndicatorDotTargets.find(dot => dot.hasAttribute("aria-current") && dot.dataset.binderNum)
    if (openPage) this.currentBinder = openPage.dataset.binderNum
    this.currentBinder ||= "1"

    this.pageIndicatorDotTargets.forEach(dot => {
      if (dot.dataset.binderNum) dot.hidden = dot.dataset.binderNum !== this.currentBinder
    })
    this.binderTabTargets.forEach(tab => {
      if (tab.dataset.binderNum === this.currentBinder) {
        tab.setAttribute("aria-current", "true")
      } else {
        tab.removeAttribute("aria-current")
      }
    })
  }

  showHelp() {
    this.helpModalTarget.style.display = "flex"
  }

  hideHelp() {
    this.helpModalTarget.style.display = "none"
  }

  // A click on the dark area around the help, not inside it
  hideHelpFromBackdrop(event) {
    if (event.target === this.helpModalTarget) this.hideHelp()
  }
}
