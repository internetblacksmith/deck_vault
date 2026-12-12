# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ApplicationCable::Connection, type: :channel do
  let(:user) { create(:user) }
  let(:cookie_name) { Rails.application.config.session_options[:key] }

  def connect_with_session(session)
    # The test cookie jar treats a hash as cookie options, so wrap the session
    cookies.encrypted[cookie_name] = { value: session }
    connect '/cable'
  end

  it 'connects a logged-in user' do
    connect_with_session('user_id' => user.id, 'session_token' => user.session_token)

    expect(connection.current_user).to eq(user)
  end

  it 'rejects a visitor without a session cookie' do
    expect { connect '/cable' }.to have_rejected_connection
  end

  it 'rejects a session without a token' do
    expect { connect_with_session('user_id' => user.id) }.to have_rejected_connection
  end

  it 'rejects a session whose token was replaced by a logout' do
    old_token = user.session_token
    user.regenerate_session_token

    expect { connect_with_session('user_id' => user.id, 'session_token' => old_token) }.to have_rejected_connection
  end

  it 'rejects a session for a user that no longer exists' do
    expect { connect_with_session('user_id' => 0, 'session_token' => 'anything') }.to have_rejected_connection
  end
end
