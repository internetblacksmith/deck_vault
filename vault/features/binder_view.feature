Feature: Binder View
  As a collector
  I want to view my cards in a binder layout
  So that I can see my collection organized like a physical binder

  Background:
    Given I am logged in
    And a card set "Test Set" with code "TST" exists
    And the set has the following cards:
      | name          | collector_number |
      | Fire Dragon   | 1                |
      | Water Serpent | 2                |
      | Earth Golem   | 3                |
      | Air Elemental | 4                |

  @javascript
  Scenario: Viewing the binder with owned cards
    Given I own 2 copies of "Fire Dragon"
    And I own 1 foil copies of "Water Serpent"
    When I visit the binder view for "Test Set"
    Then I should see the stats showing "2" owned cards
    And "Fire Dragon" should appear as owned
    And "Water Serpent" should appear as owned
    And "Earth Golem" should appear as not owned
    And "Air Elemental" should appear as not owned

  @javascript
  Scenario: Viewing quantity badges on owned cards
    Given I own 3 copies of "Fire Dragon"
    And I own 2 foil copies of "Fire Dragon"
    When I visit the binder view for "Test Set"
    Then "Fire Dragon" should show a quantity badge of "×3"
    And "Fire Dragon" should show a foil quantity badge of "×2"

  @javascript
  Scenario: Editing card quantities in binder view
    When I visit the binder view for "Test Set"
    And I click on "Fire Dragon" card
    Then I should see the edit form for "Fire Dragon"
    When I set the regular quantity to "2"
    Then I should see a save confirmation
    And "Fire Dragon" should appear as owned

  @javascript
  Scenario: Closing the edit form with close button
    When I visit the binder view for "Test Set"
    And I click on "Fire Dragon" card
    Then I should see the edit form for "Fire Dragon"
    When I click the close button
    Then I should not see the edit form

  @javascript
  Scenario: Navigating binder pages
    Given the binder is configured for 1 row and 2 columns
    When I visit the binder view for "Test Set"
    Then I should see "Page 1" on the cover spread
    When I click "Next"
    Then I should see page navigation showing "Spread 2"

  @javascript
  Scenario: An arrow key turns one spread, also after a click inside the binder
    Given the binder is configured for 1 rows and 1 columns
    When I visit the binder view for "Test Set"
    And I click the "Cover" page tab
    And I press the right arrow key
    Then I should see page navigation showing "Spread 2"
    When I press the left arrow key
    Then I should see page navigation showing "Cover"

  @javascript
  Scenario: Binder settings are saved with the Save button, not on each change
    When I visit the binder view for "Test Set"
    And I open the binder settings
    And I set the pages per binder to "12"
    Then the set should have no pages per binder
    When I save the binder settings
    Then the set should have 12 pages per binder

  @javascript
  Scenario: Page tabs show one binder at a time
    Given the binder is configured for 1 rows and 1 columns
    And the binder holds 2 pages
    When I visit the binder view for "Test Set"
    Then I should see the page tabs "1, 2"
    When I click the binder button "Binder 2"
    Then I should see the page tabs "3, 4"
    When I press the left arrow key
    And I press the left arrow key
    Then I should see the page tabs "1, 2"

  @javascript
  Scenario: The book stays in place as the pages turn
    Given the binder is configured for 1 rows and 1 columns
    When I visit the binder view for "Test Set"
    Then the open page tab should be as tall as the other tabs
    When I click "Next"
    Then I should see page navigation showing "Spread 2"
    And the open page tab should be as tall as the other tabs

  @javascript
  Scenario: Binder stats reflect collection accurately
    Given I own 2 copies of "Fire Dragon"
    And I own 1 copies of "Water Serpent"
    And I own 0 copies of "Earth Golem"
    When I visit the binder view for "Test Set"
    Then I should see the stats showing "2" owned cards
    And I should see "50.0%" completion

  @javascript
  Scenario: Viewing a double-faced card
    Given a card set "Art Set" with code "ART" exists
    And the set has a double-faced card "Aang // Avatar Aang"
    When I visit the binder view for "Art Set"
    Then I should see the flip button for "Aang // Avatar Aang"
    And I should see the edit button for "Aang // Avatar Aang"

  @javascript
  Scenario: Using the edit button to open quantity editor
    When I visit the binder view for "Test Set"
    And I click the edit button on "Fire Dragon"
    Then I should see the edit form for "Fire Dragon"
    When I set the regular quantity to "1"
    Then I should see a save confirmation

  @javascript
  Scenario: Flipping a double-faced card
    Given a card set "Art Set" with code "ART" exists
    And the set has a double-faced card "Aang // Avatar Aang" with back image
    When I visit the binder view for "Art Set"
    And I click the flip button on "Aang // Avatar Aang"
    Then the card image should show the back face

  @javascript
  Scenario: Viewing NEW badge on recently imported cards
    Given I own 2 copies of "Fire Dragon" marked for placement
    When I visit the binder view for "Test Set"
    Then I should see the NEW badge on "Fire Dragon"

  @javascript
  Scenario: Cards without placement marker do not show NEW badge
    Given I own 2 copies of "Fire Dragon"
    When I visit the binder view for "Test Set"
    Then I should not see the NEW badge on "Fire Dragon"

  @javascript
  Scenario: Clicking NEW badge clears the placement marker
    Given I own 2 copies of "Fire Dragon" marked for placement
    When I visit the binder view for "Test Set"
    Then I should see the NEW badge on "Fire Dragon"
    When I click the NEW badge on "Fire Dragon"
    Then I should not see the NEW badge on "Fire Dragon"
    And "Fire Dragon" should not need placement

  @javascript
  Scenario: Marking all new cards as placed removes the badges and keeps the open page
    Given I own 2 copies of "Fire Dragon" marked for placement
    And I own 1 copies of "Water Serpent" marked for placement
    And the binder is configured for 1 rows and 1 columns
    When I visit the binder view for "Test Set"
    And I click "Next"
    Then I should see the button "Mark all 2 new as placed"
    When I confirm and click "Mark all 2 new as placed"
    Then I should see "2 cards marked as placed"
    And I should see page navigation showing "Spread 2"
    And I should not see a NEW badge or count anywhere
    And no card of the set should be marked for placement
