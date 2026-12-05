require "test_helper"

class Zakat::BookletsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in users(:family_admin)
    ensure_tailwind_build
  end

  test "opens the booklet in a dialog, on its cover" do
    get zakat_booklet_path, headers: { "Turbo-Frame" => "modal" }

    assert_response :success
    assert_select "turbo-frame#modal dialog [data-zakat-booklet-target=page]", count: 4
    assert_select "[data-zakat-booklet-target=page]:not(.hidden)", count: 1
    assert_select "[data-zakat-booklet-target=page] article", count: 8
    assert_select ".translation_missing", count: 0
  end

  test "needs a signed in user" do
    reset!

    get zakat_booklet_path

    assert_redirected_to new_session_path
  end
end
