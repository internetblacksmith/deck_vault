# frozen_string_literal: true

# The downloaded sets as they stand on the shelf of the sets page: each main
# set with the sets related to it, so the sets that share a binder are
# together.
class Library
  Volume = Struct.new(:main, :related)

  def initialize(card_sets)
    @card_sets = card_sets.to_a
  end

  # One volume per main set, newest first. A set whose parent is not
  # downloaded stands as a main set.
  def volumes
    codes = @card_sets.map(&:code)
    mains = @card_sets.reject { |set| codes.include?(set.parent_set_code) }

    mains.sort { |a, b| [ b.released_at.to_s, a.name ] <=> [ a.released_at.to_s, b.name ] }
         .map { |main| Volume.new(main, related_to(main)) }
  end

  private

  # The sets under a set in binder order, each followed by the sets under it
  def related_to(card_set)
    children = by_parent.fetch(card_set.code, [])
    children.sort_by { |set| [ set.binder_position ? 0 : 1, set.binder_position.to_i, set.id ] }
            .flat_map { |set| [ set, *related_to(set) ] }
  end

  def by_parent
    @by_parent ||= @card_sets.group_by(&:parent_set_code)
  end
end
