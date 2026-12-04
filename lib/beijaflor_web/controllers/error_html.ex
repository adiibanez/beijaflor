defmodule BeijaflorWeb.ErrorHTML do
  use BeijaflorWeb, :html

  def render(template, _assigns), do: Phoenix.Controller.status_message_from_template(template)
end
