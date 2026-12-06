defmodule Beijaflor.Cockpits.Persona do
  @moduledoc "Alguien que ha entrado con su correo o con Google."
  use Ecto.Schema

  schema "personas" do
    field :correo, :string
    field :nombre, :string
    field :google, :string
    field :creado, :integer
  end
end

defmodule Beijaflor.Cockpits.Cockpit do
  @moduledoc "Un cockpit de Adrián: un tema delicado de su vida donde quiere copilotos."
  use Ecto.Schema

  schema "cockpits" do
    field :nombre, :string
    field :creado, :integer
  end
end

defmodule Beijaflor.Cockpits.Copiloto do
  @moduledoc "Una persona sentada en un cockpit."
  use Ecto.Schema

  schema "copilotos" do
    field :cockpit_id, :integer
    field :persona_id, :integer
    field :desde, :integer
  end
end

defmodule Beijaflor.Cockpits.Solicitud do
  @moduledoc "Alguien que pide ser copiloto de un tema. Decide Adrián."
  use Ecto.Schema

  schema "solicitudes" do
    field :persona_id, :integer
    field :tema, :string
    field :texto, :string
    field :estado, :string, default: "pendiente"
    field :cockpit_id, :integer
    field :creado, :integer
  end
end
