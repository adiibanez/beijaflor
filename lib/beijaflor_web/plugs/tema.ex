defmodule BeijaflorWeb.Plugs.Tema do
  @moduledoc """
  Decide el tema: `?tema=xx` manda y se recuerda en la sesión; si no, el que se eligió
  antes; si no, el de siempre.
  """
  import Plug.Conn
  alias Beijaflor.Temas

  def init(opts), do: opts

  def call(conn, _opts) do
    tema =
      Enum.find(
        [conn.params["tema"], get_session(conn, :tema)],
        Temas.defecto(),
        &(is_binary(&1) and Temas.valido?(&1))
      )

    conn
    |> put_session(:tema, tema)
    |> assign(:tema, tema)
  end
end
