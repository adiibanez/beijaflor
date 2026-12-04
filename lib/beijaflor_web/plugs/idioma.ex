defmodule BeijaflorWeb.Plugs.Idioma do
  @moduledoc """
  Decide el idioma: `?lang=xx` manda y se recuerda en la sesión; si no, el que
  se eligió antes; si no, el del navegador; si no, español.
  """
  import Plug.Conn
  alias Beijaflor.I18n

  def init(opts), do: opts

  def call(conn, _opts) do
    pedidos = del_navegador(conn)

    lang =
      Enum.find(
        [conn.params["lang"], get_session(conn, :lang), List.first(pedidos)],
        I18n.defecto(),
        &(is_binary(&1) and I18n.valido?(&1))
      )

    conn
    |> put_session(:lang, lang)
    # Los que pide el navegador se ofrecen los primeros en el selector.
    |> put_session(:sugeridos, Enum.take(pedidos, 4))
    |> assign(:lang, lang)
    |> assign(:descripcion, I18n.textos(lang)["sub"])
  end

  defp del_navegador(conn) do
    case get_req_header(conn, "accept-language") do
      [valor | _] -> I18n.del_navegador(valor)
      _ -> []
    end
  end
end
