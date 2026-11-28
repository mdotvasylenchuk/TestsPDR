module ApplicationHelper
  def navigation_link(label, path, active:)
    link_to label, path, class: "nav-link#{' nav-link-current' if active}", aria: { current: ("page" if active) }
  end
end
