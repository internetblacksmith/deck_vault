require 'rails_helper'

RSpec.describe 'Authentication', type: :request do
  describe 'GET /login' do
    it 'returns a successful response' do
      get login_path
      expect(response).to be_successful
    end

    it 'links the icon files, which exist' do
      get login_path

      icons = Nokogiri::HTML(response.body).css('link[rel="icon"], link[rel="apple-touch-icon"]').map { |link| link['href'] }

      expect(icons).to eq(%w[/icon.svg /icon.png /icon.png])
      expect(icons.uniq).to all(satisfy { |href| Rails.public_path.join(href.delete_prefix('/')).file? })
    end

    it 'returns HTML' do
      get login_path
      expect(response.content_type).to include('text/html')
    end

    it 'displays login form' do
      get login_path
      expect(response.body).to include('Sign in')
    end
  end

  describe 'page assets' do
    # A plain /assets/tailwind.css link is not served in production, where
    # only fingerprinted files exist
    it 'links the stylesheet by its fingerprinted path' do
      get login_path

      expect(response.body).to match(%r{<link rel="stylesheet" href="/assets/tailwind-[0-9a-f]+\.css"})
    end
  end

  describe 'POST /login' do
    let(:user) { create(:user, username: 'testuser', password: 'password123', password_confirmation: 'password123') }

    context 'with valid credentials' do
      it 'creates a session' do
        post login_path, params: { username: user.username, password: 'password123' }
        expect(session[:user_id]).to eq(user.id)
      end

      it 'redirects to home' do
        post login_path, params: { username: user.username, password: 'password123' }
        expect(response).to redirect_to(root_path)
      end

      it 'shows success message' do
        post login_path, params: { username: user.username, password: 'password123' }
        follow_redirect!
        expect(flash[:notice]).to include('Logged in successfully')
      end
    end

    context 'with invalid username' do
      it 'does not create a session' do
        post login_path, params: { username: 'wronguser', password: 'password123' }
        expect(session[:user_id]).to be_nil
      end

      it 'redirects to login' do
        post login_path, params: { username: 'wronguser', password: 'password123' }
        expect(response).to redirect_to(login_path)
      end

      it 'shows error message' do
        post login_path, params: { username: 'wronguser', password: 'password123' }
        follow_redirect!
        expect(flash[:alert]).to include('Invalid username or password')
      end
    end

    context 'with invalid password' do
      it 'does not create a session' do
        post login_path, params: { username: user.username, password: 'wrongpassword' }
        expect(session[:user_id]).to be_nil
      end

      it 'shows error message' do
        post login_path, params: { username: user.username, password: 'wrongpassword' }
        follow_redirect!
        expect(flash[:alert]).to include('Invalid username or password')
      end
    end

    context 'with missing username' do
      it 'does not create a session' do
        post login_path, params: { username: '', password: 'password123' }
        expect(session[:user_id]).to be_nil
      end
    end

    context 'with missing password' do
      it 'does not create a session' do
        post login_path, params: { username: user.username, password: '' }
        expect(session[:user_id]).to be_nil
      end
    end
  end

  describe 'GET /sign_up' do
    it 'returns a successful response' do
      get sign_up_path
      expect(response).to be_successful
    end

    it 'returns HTML' do
      get sign_up_path
      expect(response.content_type).to include('text/html')
    end

    it 'displays signup form' do
      get sign_up_path
      expect(response.body).to include('Create Account')
    end
  end

  describe 'POST /sign_up' do
    context 'with valid parameters' do
      let(:valid_params) do
        {
          user: {
            username: 'newuser',
            password: 'SecurePassword123!',
            password_confirmation: 'SecurePassword123!'
          }
        }
      end

      it 'creates a new user' do
        expect {
          post sign_up_path, params: valid_params
        }.to change(User, :count).by(1)
      end

      it 'creates a session' do
        post sign_up_path, params: valid_params
        expect(session[:user_id]).to be_present
      end

      it 'redirects to home' do
        post sign_up_path, params: valid_params
        expect(response).to redirect_to(root_path)
      end

      it 'shows success message' do
        post sign_up_path, params: valid_params
        follow_redirect!
        expect(flash[:notice]).to include('Account created successfully')
      end

      it 'stores username correctly' do
        post sign_up_path, params: valid_params
        user = User.find_by(username: 'newuser')
        expect(user).to be_present
        expect(user.authenticate('SecurePassword123!')).to be_truthy
      end
    end

    context 'with invalid username' do
      let(:invalid_params) do
        {
          user: {
            username: 'a@b',
            password: 'SecurePassword123!',
            password_confirmation: 'SecurePassword123!'
          }
        }
      end

      it 'does not create a user' do
        expect {
          post sign_up_path, params: invalid_params
        }.not_to change(User, :count)
      end

      it 'returns unprocessable content status' do
        post sign_up_path, params: invalid_params
        expect(response).to have_http_status(422)
      end

      it 'shows error messages' do
        post sign_up_path, params: invalid_params
        expect(response.body).to include('error')
      end
    end

    context 'with duplicate username' do
      before do
        create(:user, username: 'existinguser')
        allow(ENV).to receive(:[]).and_call_original
        allow(ENV).to receive(:[]).with(User::SIGN_UP_ENV_VAR).and_return('true')
      end

      let(:duplicate_params) do
        {
          user: {
            username: 'existinguser',
            password: 'SecurePassword123!',
            password_confirmation: 'SecurePassword123!'
          }
        }
      end

      it 'does not create a user' do
        initial_count = User.count
        post sign_up_path, params: duplicate_params
        expect(User.count).to eq(initial_count)
      end

      it 'shows error message' do
        post sign_up_path, params: duplicate_params
        expect(response.body).to include('error')
      end
    end

    context 'with password mismatch' do
      let(:mismatch_params) do
        {
          user: {
            username: 'newuser',
            password: 'SecurePassword123!',
            password_confirmation: 'DifferentPassword123!'
          }
        }
      end

      it 'does not create a user' do
        expect {
          post sign_up_path, params: mismatch_params
        }.not_to change(User, :count)
      end

      it 'shows error message' do
        post sign_up_path, params: mismatch_params
        expect(response.body).to include('error')
      end
    end

    context 'with missing password' do
      let(:no_password_params) do
        {
          user: {
            username: 'newuser',
            password: '',
            password_confirmation: ''
          }
        }
      end

      it 'does not create a user' do
        expect {
          post sign_up_path, params: no_password_params
        }.not_to change(User, :count)
      end
    end
  end

  describe 'Login rate limit' do
    let(:user) { create(:user) }
    let(:good) { { username: user.username, password: 'SecurePassword123!' } }
    let(:bad) { { username: user.username, password: 'wrong' } }

    def fail_logins(count, **options)
      count.times { post login_path, params: bad, **options }
    end

    it 'locks the client out after too many failed logins, even with the right password' do
      fail_logins(LoginThrottle::MAX_ATTEMPTS)

      post login_path, params: good

      expect(response).to redirect_to(login_path)
      expect(flash[:alert]).to include('Too many login attempts')
      expect(session[:user_id]).to be_nil
    end

    it 'still lets the client in one attempt below the limit' do
      fail_logins(LoginThrottle::MAX_ATTEMPTS - 1)

      post login_path, params: good

      expect(response).to redirect_to(root_path)
    end

    it 'starts counting again after a successful login' do
      fail_logins(LoginThrottle::MAX_ATTEMPTS - 1)
      post login_path, params: good
      fail_logins(LoginThrottle::MAX_ATTEMPTS - 1)

      post login_path, params: good

      expect(response).to redirect_to(root_path)
    end

    it 'does not lock out other client addresses' do
      fail_logins(LoginThrottle::MAX_ATTEMPTS, headers: { 'REMOTE_ADDR' => '198.51.100.7' })

      post login_path, params: good, headers: { 'REMOTE_ADDR' => '198.51.100.8' }

      expect(response).to redirect_to(root_path)
    end

    it 'lets the client in again once the lockout has passed' do
      fail_logins(LoginThrottle::MAX_ATTEMPTS)

      travel_to(LoginThrottle::LOCKOUT.from_now + 1.second) do
        post login_path, params: good
      end

      expect(response).to redirect_to(root_path)
    end
  end

  describe 'Session reset' do
    let(:user) { create(:user, password: 'SecurePassword123!', password_confirmation: 'SecurePassword123!') }

    it 'starts a new session on login' do
      get login_path
      anonymous_session_id = session.id.to_s

      post login_path, params: { username: user.username, password: 'SecurePassword123!' }

      expect(anonymous_session_id).to be_present
      expect(session.id.to_s).not_to eq(anonymous_session_id)
      expect(session[:user_id]).to eq(user.id)
    end

    it 'starts a new session on sign up' do
      get sign_up_path
      anonymous_session_id = session.id.to_s

      post sign_up_path, params: {
        user: { username: 'newuser', password: 'SecurePassword123!', password_confirmation: 'SecurePassword123!' }
      }

      expect(anonymous_session_id).to be_present
      expect(session.id.to_s).not_to eq(anonymous_session_id)
    end

    it 'discards the whole session on logout' do
      post login_path, params: { username: user.username, password: 'SecurePassword123!' }
      logged_in_session_id = session.id.to_s

      delete logout_path

      expect(session[:user_id]).to be_nil
      expect(session.id.to_s).not_to eq(logged_in_session_id)
    end
  end

  describe 'Session revocation' do
    let(:user) { create(:user) }
    let(:cookie_name) { Rails.application.config.session_options[:key] }

    def log_in
      post login_path, params: { username: user.username, password: 'SecurePassword123!' }
    end

    it 'rejects a session cookie copied before logout' do
      log_in
      copied_cookie = cookies[cookie_name]
      delete logout_path

      cookies[cookie_name] = copied_cookie
      get root_path

      expect(copied_cookie).to be_present
      expect(response).to redirect_to(login_path)
    end

    it 'accepts the same cookie while the user is still logged in' do
      log_in
      copied_cookie = cookies[cookie_name]

      open_session do |other_browser|
        other_browser.cookies[cookie_name] = copied_cookie
        other_browser.get root_path

        expect(other_browser.response).to be_successful
      end
    end

    it 'logs out every other session of the user' do
      log_in

      open_session do |other_browser|
        other_browser.post login_path, params: { username: user.username, password: 'SecurePassword123!' }
        other_browser.delete logout_path
      end
      get root_path

      expect(response).to redirect_to(login_path)
    end

    it 'rejects a session whose token no longer matches' do
      log_in
      user.regenerate_session_token

      get root_path

      expect(response).to redirect_to(login_path)
    end

    it 'closes the open websockets of the user on logout' do
      log_in

      expect { delete logout_path }
        .to have_broadcasted_to("action_cable/#{user.to_gid_param}").with(type: 'disconnect', reconnect: false)
    end

    it 'lets the user log in again after logout' do
      log_in
      delete logout_path
      log_in

      get root_path
      expect(response).to be_successful
    end
  end

  describe 'Sign-up token' do
    let(:params) do
      { user: { username: 'owner', password: 'SecurePassword123!', password_confirmation: 'SecurePassword123!' } }
    end

    before do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with(User::SIGN_UP_TOKEN_ENV_VAR).and_return(token)
    end

    context 'when a token is configured' do
      let(:token) { 's3cret-token' }

      it 'asks for the token on the sign-up page' do
        get sign_up_path

        expect(response.body).to include('name="sign_up_token"')
      end

      it 'creates the account with the right token' do
        expect { post sign_up_path, params: params.merge(sign_up_token: token) }.to change(User, :count).by(1)
        expect(response).to redirect_to(root_path)
      end

      it 'refuses a wrong token' do
        expect { post sign_up_path, params: params.merge(sign_up_token: 'guess') }.not_to change(User, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('Sign-up token is not correct')
        expect(session[:user_id]).to be_nil
      end

      it 'refuses a missing token' do
        expect { post sign_up_path, params: params }.not_to change(User, :count)
        expect(response).to have_http_status(:unprocessable_content)
      end

      it 'does not show the token in the page after a wrong attempt' do
        post sign_up_path, params: params.merge(sign_up_token: 'guess')

        expect(response.body).not_to include(token)
      end
    end

    context 'when no token is configured' do
      let(:token) { nil }

      it 'does not ask for a token' do
        get sign_up_path

        expect(response.body).not_to include('name="sign_up_token"')
      end

      it 'creates the account without one' do
        expect { post sign_up_path, params: params }.to change(User, :count).by(1)
      end
    end
  end

  describe 'Sign up once an account exists' do
    let(:params) do
      { user: { username: 'seconduser', password: 'SecurePassword123!', password_confirmation: 'SecurePassword123!' } }
    end

    before { create(:user) }

    context 'without ALLOW_SIGN_UP' do
      it 'redirects the sign up page to login' do
        get sign_up_path

        expect(response).to redirect_to(login_path)
        expect(flash[:alert]).to include('Sign up is closed')
      end

      it 'does not create a second user' do
        expect { post sign_up_path, params: params }.not_to change(User, :count)
        expect(response).to redirect_to(login_path)
      end

      it 'does not log the visitor in' do
        post sign_up_path, params: params

        get root_path
        expect(response).to redirect_to(login_path)
      end

      it 'hides the sign up link on the login page' do
        get login_path

        expect(response.body).not_to include(sign_up_path)
      end
    end

    context 'with ALLOW_SIGN_UP=true' do
      before do
        allow(ENV).to receive(:[]).and_call_original
        allow(ENV).to receive(:[]).with(User::SIGN_UP_ENV_VAR).and_return('true')
      end

      it 'creates the user' do
        expect { post sign_up_path, params: params }.to change(User, :count).by(1)
      end

      it 'shows the sign up link on the login page' do
        get login_path

        expect(response.body).to include(sign_up_path)
      end
    end
  end

  describe 'DELETE /logout' do
    let(:user) { create(:user) }

    context 'when user is logged in' do
      before do
        post login_path, params: { username: user.username, password: 'SecurePassword123!' }
      end

      it 'clears the session' do
        delete logout_path
        expect(session[:user_id]).to be_nil
      end

      it 'redirects to login' do
        delete logout_path
        expect(response).to redirect_to(login_path)
      end

      it 'shows success message' do
        delete logout_path
        follow_redirect!
        expect(flash[:notice]).to include('Logged out successfully')
      end
    end
  end

  describe 'Protected routes' do
    let(:user) { create(:user) }

    context 'when not logged in' do
      it 'redirects to login from card_sets#index' do
        get card_sets_path
        expect(response).to redirect_to(login_path)
      end

      it 'shows alert' do
        get card_sets_path
        follow_redirect!
        expect(flash[:alert]).to include('Please log in first')
      end
    end

    context 'when logged in' do
      before do
        post login_path, params: { username: user.username, password: 'SecurePassword123!' }
      end

      it 'allows access to root' do
        get root_path
        expect(response).to be_successful
      end

      it 'does not redirect' do
        get root_path
        expect(response).not_to redirect_to(login_path)
      end
    end
  end

  describe 'Session persistence' do
    let(:user) { create(:user) }

    it 'maintains session across requests' do
      post login_path, params: { username: user.username, password: 'SecurePassword123!' }
      session_id = session[:user_id]

      get root_path
      expect(session[:user_id]).to eq(session_id)
    end

    it 'uses same session after logout' do
      post login_path, params: { username: user.username, password: 'SecurePassword123!' }
      original_session = session[:user_id]

      delete logout_path
      expect(session[:user_id]).to be_nil
      expect(session[:user_id]).not_to eq(original_session)
    end
  end

  describe 'Unauthenticated routes' do
    it 'allows access to login without authentication' do
      get login_path
      expect(response).to be_successful
    end

    it 'allows access to signup without authentication' do
      get sign_up_path
      expect(response).to be_successful
    end

    it 'allows POST to login without authentication' do
      user = create(:user)
      post login_path, params: { username: user.username, password: 'SecurePassword123!' }
      expect(response).to redirect_to(root_path)
    end

    it 'allows POST to signup without authentication' do
      post sign_up_path, params: {
        user: {
          username: 'newuser',
          password: 'SecurePassword123!',
          password_confirmation: 'SecurePassword123!'
        }
      }
      expect(response).to redirect_to(root_path)
    end
  end
end
