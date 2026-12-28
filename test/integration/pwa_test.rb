require "test_helper"

class PwaTest < ActionDispatch::IntegrationTest
  test "service worker is public JavaScript but packs require a session" do
    get "/service-worker"
    assert_response :success
    assert_includes %w[text/javascript application/javascript], response.media_type
    assert_includes response.body, "respondWith"
    get "/offline"
    assert_redirected_to new_session_path
  end

  test "manifest is public and provides installable icons" do
    get "/manifest.json"
    assert_response :success
    assert_includes ["application/manifest+json", "application/json"], response.media_type
    manifest = JSON.parse(response.body)
    assert_equal "Мої ПДР", manifest.fetch("name")
    assert_equal "/", manifest.fetch("start_url")
    assert_equal "standalone", manifest.fetch("display")
    %w[192x192 512x512].each do |size|
      icon = manifest.fetch("icons").find { |entry| entry["sizes"] == size }
      assert icon, "Missing #{size} install icon"
      png = File.binread(Rails.root.join("public", icon.fetch("src").delete_prefix("/")))
      assert_equal size.split("x").map(&:to_i), png.byteslice(16, 8).unpack("NN")
    end
  end

  test "login page exposes install metadata and manual installation help" do
    get new_session_path
    assert_response :success
    assert_select 'link[rel="manifest"][href="/manifest.json"]'
    assert_select 'link[rel="icon"][type="image/svg+xml"]'
    assert_select 'link[rel="apple-touch-icon"]'
    assert_select 'meta[name="theme-color"]'
    assert_select 'details[data-pwa-install]', text: /На початковий екран/
    assert_select 'button[data-pwa-install-button][hidden]', text: "Встановити"
  end
end
