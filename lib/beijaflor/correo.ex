defmodule Beijaflor.Correo do
  @moduledoc """
  Mandar correos (el enlace mágico). Todavía no hay servicio de correo contratado: mientras
  tanto `configurado?/0` dice que no y los enlaces se apuntan en la trastienda
  (`Beijaflor.Cockpits.apuntar_pendiente/2`). Cuando Adrián dé la cuenta, se rellena `enviar/3`.
  """
  def configurado?, do: false
  def enviar(_para, _asunto, _texto), do: {:error, :sin_servicio}
end
