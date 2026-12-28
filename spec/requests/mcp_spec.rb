# frozen_string_literal: true

describe 'MCP' do
  let(:account) { create(:account) }
  let(:author) { create(:user, account:) }
  let(:token) { author.mcp_tokens.create!(name: 'Test').token }
  let(:headers) { { 'Authorization' => "Bearer #{token}", 'Content-Type' => 'application/json' } }

  before do
    create(:account_config, account:, key: AccountConfig::ENABLE_MCP_KEY, value: true)
  end

  describe 'GET /mcp' do
    it 'returns method not allowed' do
      get '/mcp', headers: headers.merge('Accept' => 'text/event-stream')

      expect(response).to have_http_status(:method_not_allowed)
      expect(response.headers['Allow']).to eq('POST')
    end

    it 'returns unauthorized without a token' do
      get '/mcp'

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'POST /mcp' do
    it 'responds to ping' do
      post '/mcp', headers:, params: { jsonrpc: '2.0', id: 1, method: 'ping' }.to_json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq('jsonrpc' => '2.0', 'id' => 1, 'result' => {})
    end

    describe 'create_template' do
      let(:url) { 'https://example.com/missing.pdf' }
      let(:params) do
        {
          jsonrpc: '2.0',
          id: 1,
          method: 'tools/call',
          params: { name: 'create_template', arguments: { name: 'Test', url: } }
        }
      end

      it 'returns a tool error when the file URL responds with an error' do
        stub_request(:get, url).to_return(status: 404)

        expect { post '/mcp', headers:, params: params.to_json }.not_to change(Template, :count)

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body['result']).to eq(
          'content' => [{ 'type' => 'text', 'text' => "Error loading: #{url}" }], 'isError' => true
        )
      end

      it 'returns a tool error when the file host is unreachable' do
        stub_request(:get, url).to_raise(Faraday::ConnectionFailed.new('Failed to open TCP connection'))

        expect { post '/mcp', headers:, params: params.to_json }.not_to change(Template, :count)

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body['result']).to eq(
          'content' => [{ 'type' => 'text', 'text' => 'Unable to download file' }], 'isError' => true
        )
      end
    end
  end
end
