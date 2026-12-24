module ApplicationHelper
  def navigation_link(label, path, active:, icon_name: nil)
    link_to path, class: "nav-link#{' nav-link-current' if active}", aria: { current: ("page" if active), label: label }, title: label do
      icon_name ? safe_join([icon(icon_name), tag.span(label, class: "hidden sm:inline")]) : label
    end
  end
end
