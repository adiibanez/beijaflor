defmodule Beijaflor.Pulso.Minuto do
  @moduledoc """
  El resumen de un minuto de pulso. Se rehace a partir de las medidas de ese minuto cada
  vez que llegan medidas nuevas, así que siempre se puede reconstruir desde `pulso`.
  """
  use Ecto.Schema

  # Inicio del minuto, en milisegundos desde 1970.
  @primary_key {:minuto, :integer, autogenerate: false}
  schema "pulso_minutos" do
    field :n, :integer
    field :hr_suma, :integer
    field :hr_min, :integer
    field :hr_max, :integer
    # Para la variabilidad: ver `Beijaflor.Pulso.Variabilidad.pares/1`.
    field :rr_pares, :integer
    field :rr_cuadrados, :float
  end
end
