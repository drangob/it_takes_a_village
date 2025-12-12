defmodule ItTakesAVillageWeb.UIComponents do
  @moduledoc """
  App-specific UI components for shared Tailwind/daisyUI patterns.

  Keep these components small and declarative so templates stay consistent.
  """

  use Phoenix.Component
  use Gettext, backend: ItTakesAVillageWeb.Gettext

  import ItTakesAVillageWeb.CoreComponents

  attr :max_width, :atom,
    values: [:sm, :md, :lg, :xl, :two_xl, :four_xl, :six_xl],
    default: :six_xl

  attr :class, :any, default: []
  slot :inner_block, required: true

  def page(assigns) do
    ~H"""
    <div class={["mx-auto w-full", max_width_class(@max_width), @class]}>
      {render_slot(@inner_block)}
    </div>
    """
  end

  attr :title, :any, required: true
  attr :subtitle, :any, default: nil
  slot :actions

  def page_header(assigns) do
    ~H"""
    <div class={["flex items-start justify-between gap-4", @actions == [] && "justify-start"]}>
      <div class="min-w-0">
        <h1 class="text-3xl font-bold truncate">{@title}</h1>
        <p :if={not is_nil(@subtitle)} class="mt-1 text-base-content/70">{@subtitle}</p>
      </div>
      <div :if={@actions != []} class="flex-none flex items-center gap-2">
        {render_slot(@actions)}
      </div>
    </div>
    """
  end

  attr :variant, :atom, values: [:default, :danger], default: :default
  attr :class, :any, default: []
  attr :body_class, :any, default: []
  slot :inner_block, required: true

  def card(assigns) do
    ~H"""
    <div class={["card", card_variant_class(@variant), @class]}>
      <div class={["card-body", @body_class]}>
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  attr :navigate, :string, required: true
  attr :class, :any, default: []
  attr :body_class, :any, default: []
  slot :inner_block, required: true

  def card_link(assigns) do
    ~H"""
    <.link
      navigate={@navigate}
      class={[
        "card bg-base-200 shadow-lg hover:shadow-xl transition-shadow cursor-pointer",
        @class
      ]}
    >
      <div class={["card-body", @body_class]}>
        {render_slot(@inner_block)}
      </div>
    </.link>
    """
  end

  attr :title, :any, required: true
  attr :subtitle, :any, default: nil
  attr :icon, :string, required: true
  slot :actions

  def empty_state(assigns) do
    ~H"""
    <div class="text-center py-12">
      <.icon name={@icon} class="size-16 text-base-content/30 mx-auto" />
      <h2 class="mt-4 text-xl font-semibold">{@title}</h2>
      <p :if={not is_nil(@subtitle)} class="mt-1 text-base-content/70">{@subtitle}</p>
      <div :if={@actions != []} class="mt-4 flex justify-center">
        {render_slot(@actions)}
      </div>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :title, :any, required: true
  attr :on_cancel, :string, required: true
  attr :actions_class, :any, default: []
  slot :inner_block, required: true
  slot :actions

  def modal(assigns) do
    ~H"""
    <div class="modal modal-open">
      <div class="modal-box">
        <h3 class="font-bold text-lg mb-4">{@title}</h3>
        {render_slot(@inner_block)}
        <div :if={@actions != []} class={["modal-action", @actions_class]}>
          {render_slot(@actions)}
        </div>
      </div>
      <div class="modal-backdrop" phx-click={@on_cancel}></div>
    </div>
    """
  end

  attr :variant, :atom,
    values: [:primary, :secondary, :ghost, :error, :error_outline],
    default: :primary

  attr :size, :atom, values: [:sm, :md, :lg], default: :md
  attr :type, :string, default: nil
  attr :form, :string, default: nil
  attr :class, :any, default: []
  attr :rest, :global
  slot :inner_block, required: true

  def action_button(assigns) do
    ~H"""
    <button
      type={@type}
      form={@form}
      class={["btn", button_variant_class(@variant), button_size_class(@size), @class]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  attr :title, :string, default: nil
  attr :class, :any, default: []
  attr :rest, :global
  slot :inner_block, required: true

  def icon_button(assigns) do
    ~H"""
    <button class={["btn btn-ghost btn-circle", @class]} title={@title} {@rest}>
      {render_slot(@inner_block)}
    </button>
    """
  end

  defp max_width_class(:sm), do: "max-w-sm"
  defp max_width_class(:md), do: "max-w-md"
  defp max_width_class(:lg), do: "max-w-lg"
  defp max_width_class(:xl), do: "max-w-xl"
  defp max_width_class(:two_xl), do: "max-w-2xl"
  defp max_width_class(:four_xl), do: "max-w-4xl"
  defp max_width_class(:six_xl), do: "max-w-6xl"

  defp card_variant_class(:default), do: "bg-base-200 shadow-xl"
  defp card_variant_class(:danger), do: "bg-error/10 border border-error/30"

  defp button_variant_class(:primary), do: "btn-primary"
  defp button_variant_class(:secondary), do: "btn-secondary"
  defp button_variant_class(:ghost), do: "btn-ghost"
  defp button_variant_class(:error), do: "btn-error"
  defp button_variant_class(:error_outline), do: "btn-outline btn-error"

  defp button_size_class(:sm), do: "btn-sm"
  defp button_size_class(:md), do: nil
  defp button_size_class(:lg), do: "btn-lg"
end
