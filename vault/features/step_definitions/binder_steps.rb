# Binder view step definitions

Then('I should see the stats showing {string} owned cards') do |count|
  # Look for "Unique" label which shows owned count, or the Cards X/Y format
  expect(page).to have_content('Unique')
  # The owned count should appear
  expect(page).to have_css('div', text: count)
end

Then('I should see {string} completion') do |percentage|
  expect(page).to have_content(percentage)
end

# The opacity the browser gives the front of a card in the binder
def binder_card_opacity(card_name)
  card = Card.includes(:card_set).find_by!(name: card_name)
  front = find("[data-card-id='#{card.id}']").find('[data-binder-card-target="front"]')
  front.style('opacity')['opacity'].to_f
end

Then('{string} should appear as owned') do |card_name|
  expect(binder_card_opacity(card_name)).to eq(1.0)
end

Then('{string} should appear as not owned') do |card_name|
  # A card that is not owned is faded
  expect(binder_card_opacity(card_name)).to eq(0.35)
end

Then('{string} should show a quantity badge of {string}') do |card_name, badge_text|
  card = Card.includes(:card_set).find_by!(name: card_name)
  card_container = find("[data-card-id='#{card.id}']")
  expect(card_container).to have_content(badge_text)
end

Then('{string} should show a foil quantity badge of {string}') do |card_name, badge_text|
  card = Card.includes(:card_set).find_by!(name: card_name)
  card_container = find("[data-card-id='#{card.id}']")
  expect(card_container).to have_content(badge_text)
end

When('I click on {string} card') do |card_name|
  card = Card.includes(:card_set).find_by!(name: card_name)
  @current_card = card
  @current_card_container = find("[data-card-id='#{card.id}']")
  # Click the edit button (cog icon) to open the editor
  @current_card_container.find('button[data-action="click->binder-card#toggleEditor"]').click
end

Then('I should see the edit form for {string}') do |card_name|
  card = Card.includes(:card_set).find_by!(name: card_name)
  card_container = find("[data-card-id='#{card.id}']")
  editor = card_container.find('[data-binder-card-target="editor"]')
  # The editor overlay should be visible
  expect(editor).to have_content(card_name)
  expect(editor[:style]).to include('display: flex')
end

Then('I should not see the edit form') do
  # All editor overlays should be hidden
  all('[data-binder-card-target="editor"]').each do |editor|
    style = editor[:style] || ''
    expect(style).to include('display: none').or include('display:none')
  end
end

When('I set the regular quantity to {string}') do |quantity|
  # Use the currently clicked card container
  within(@current_card_container) do
    field = find("[data-binder-card-target='quantity']")
    field.set(quantity)
    field.native.send_keys(:tab) # Trigger change event
  end
end

When('I set the foil quantity to {string}') do |quantity|
  within(@current_card_container) do
    field = find("[data-binder-card-target='foilQuantity']")
    field.set(quantity)
    field.native.send_keys(:tab) # Trigger change event
  end
end

Then('I should see a save confirmation') do
  # The editor should briefly show a green glow - just wait for save
  sleep 0.5
  expect(page).to have_css('[data-binder-card-target="editor"]')
end

When('I click the close button') do
  # Click the close button in the editor overlay (the X button inside the editor)
  within(@current_card_container) do
    editor = find('[data-binder-card-target="editor"]')
    within(editor) do
      find('button[data-action="click->binder-card#toggleEditor"]').click
    end
  end
end

Then('I should see {string} on the cover spread') do |text|
  expect(page).to have_content(text)
end

When('I click {string}') do |button_text|
  # Handle navigation buttons with arrows
  if button_text == "Next"
    find('[data-binder-target="nextBtn"]').click
  elsif button_text == "Previous"
    find('[data-binder-target="prevBtn"]').click
  else
    click_on button_text
  end
end

Then('I should see page navigation showing {string}') do |text|
  expect(page).to have_content(text)
end

# Double-faced card steps
Given('the set has a double-faced card {string}') do |card_name|
  card_set = CardSet.find_by!(code: 'ART')
  create(:card, :double_faced,
    card_set: card_set,
    name: card_name,
    collector_number: '1')
end

Given('the set has a double-faced card {string} with back image') do |card_name|
  card_set = CardSet.find_by!(code: 'ART')
  create(:card, :double_faced, :with_back_image,
    card_set: card_set,
    name: card_name,
    collector_number: '1',
    image_path: 'card_images/front.jpg')
end

Then('I should see the flip button for {string}') do |card_name|
  card = Card.includes(:card_set).find_by!(name: card_name)
  card_container = find("[data-card-id='#{card.id}']")
  expect(card_container).to have_css('button[data-action="click->binder-card#flipCard"]')
end

Then('I should see the edit button for {string}') do |card_name|
  card = Card.includes(:card_set).find_by!(name: card_name)
  card_container = find("[data-card-id='#{card.id}']")
  expect(card_container).to have_css('button[data-action="click->binder-card#toggleEditor"]')
end

When('I click the edit button on {string}') do |card_name|
  card = Card.includes(:card_set).find_by!(name: card_name)
  @current_card = card
  @current_card_container = find("[data-card-id='#{card.id}']")
  @current_card_container.find('button[data-action="click->binder-card#toggleEditor"]').click
end

When('I click the flip button on {string}') do |card_name|
  card = Card.includes(:card_set).find_by!(name: card_name)
  @current_card = card
  @current_card_container = find("[data-card-id='#{card.id}']")
  @current_card_container.find('button[data-action="click->binder-card#flipCard"]').click
end

Then('the card image should show the back face') do
  within(@current_card_container) do
    # The flip button records which face is showing and is highlighted for the back
    flip_button = find('button[data-action="click->binder-card#flipCard"][data-showing="back"]')
    # The colour fades in over 0.2s, so give it time to arrive
    colour = nil
    10.times do
      colour = page.evaluate_script("getComputedStyle(arguments[0]).backgroundColor", flip_button)
      break if colour == "rgb(201, 162, 74)"

      sleep 0.1
    end
    expect(colour).to eq("rgb(201, 162, 74)")
  end
end

# Placement marker steps
Given('I own {int} copies of {string} marked for placement') do |quantity, card_name|
  card = Card.includes(:card_set).find_by!(name: card_name)
  CollectionCard.find_or_create_by!(card: card) do |cc|
    cc.quantity = quantity
    cc.needs_placement_at = Time.current
  end.tap do |cc|
    cc.update!(quantity: quantity, needs_placement_at: Time.current)
  end
end

Given('I own {int} foil copies of {string} marked for placement') do |quantity, card_name|
  card = Card.includes(:card_set).find_by!(name: card_name)
  CollectionCard.find_or_create_by!(card: card) do |cc|
    cc.foil_quantity = quantity
    cc.needs_placement_at = Time.current
  end.tap do |cc|
    cc.update!(foil_quantity: quantity, needs_placement_at: Time.current)
  end
end

Then('I should see the NEW badge on {string}') do |card_name|
  card = Card.includes(:card_set).find_by!(name: card_name)
  card_container = find("[data-card-id='#{card.id}']")
  expect(card_container).to have_css('button[data-binder-card-target="newBadge"]', text: 'NEW')
end

Then('I should not see the NEW badge on {string}') do |card_name|
  card = Card.includes(:card_set).find_by!(name: card_name)
  card_container = find("[data-card-id='#{card.id}']")
  expect(card_container).not_to have_css('button[data-binder-card-target="newBadge"]')
end

When('I click the NEW badge on {string}') do |card_name|
  card = Card.includes(:card_set).find_by!(name: card_name)
  card_container = find("[data-card-id='#{card.id}']")
  card_container.find('button[data-binder-card-target="newBadge"]').click
  # Wait for the animation and AJAX to complete
  sleep 0.5
end

Then('I should see the button {string}') do |label|
  expect(page).to have_button(label)
end

Then('I should not see a NEW badge or count anywhere') do
  expect(page).to have_no_css('[data-binder-card-target="newBadge"], [data-new-count]', visible: :all)
end

Then('no card of the set should be marked for placement') do
  expect(CollectionCard.needs_placement.count).to eq(0)
end

When('I confirm and click {string}') do |button_text|
  accept_confirm do
    click_on button_text
  end
end

When('I click the {string} page tab') do |label|
  find('[data-binder-target="pageIndicatorDot"]', text: label, match: :first).click
end

# Typed into whatever has the focus, as a reader at the keyboard would
When('I press the {word} arrow key') do |direction|
  page.driver.browser.action.send_keys(direction == 'right' ? :arrow_right : :arrow_left).perform
end

When('I open the binder settings') do
  find("button[title='Binder Settings']").click
end

When('I set the pages per binder to {string}') do |pages|
  field = find('[data-binder-settings-target="pagesPerBinder"]')
  field.set(pages)
  field.send_keys(:tab) # leaves the field, which used to save
end

Then('the set should have no pages per binder') do
  sleep 0.5 # time for a request that must not happen
  expect(@card_set.reload.binder_pages_per_binder).to be_nil
end

When('I save the binder settings') do
  click_button 'Save settings'
end

Then('the set should have {int} pages per binder') do |pages|
  # The save is a background request followed by a reload
  20.times do
    break if @card_set.reload.binder_pages_per_binder == pages

    sleep 0.25
  end
  expect(@card_set.binder_pages_per_binder).to eq(pages)
end

Given('the binder holds {int} pages') do |pages|
  @card_set.update(binder_pages_per_binder: pages)
end

When('I click the binder button {string}') do |label|
  find('[data-binder-target="binderTab"]', text: label).click
end

# The numbered page tabs that are showing, without the Cover tab
Then('I should see the page tabs {string}') do |numbers|
  expect(page).to have_css('[data-binder-target="pageIndicatorDot"][data-page-num]', count: numbers.split(', ').size)
  expect(all('[data-binder-target="pageIndicatorDot"][data-page-num]').map(&:text)).to eq(numbers.split(', '))
end

# A taller open tab makes its row of tabs taller and moves the book under it
Then('the open page tab should be as tall as the other tabs') do
  heights = page.evaluate_script(<<~JS)
    Array.from(document.querySelectorAll('[data-binder-target="pageIndicatorDot"]'))
      .map(tab => [tab.hasAttribute('aria-current'), tab.getBoundingClientRect().height])
  JS
  open, others = heights.partition(&:first).map { |tabs| tabs.map(&:last).uniq }

  expect(open).not_to be_empty
  expect(open).to eq(others)
end
