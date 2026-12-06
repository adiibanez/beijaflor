defmodule Beijaflor.Consumo.Uso do
  @moduledoc "Un uso de un modelo propio: cuánto, no qué ni quién."
  use Ecto.Schema

  schema "consumos" do
    field :modelo, :string
    field :tokens_entrada, :integer, default: 0
    field :tokens_salida, :integer, default: 0
    field :ms, :integer, default: 0
    field :creado, :integer
  end
end
