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
  attr :rest, :global, include: ~w(x-data x-bind x-on x-show x-cloak)
  slot :inner_block, required: true

  def card(assigns) do
    ~H"""
    <div class={["card", card_variant_class(@variant), @class]} {@rest}>
      <div class={["card-body", @body_class]}>
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  attr :navigate, :string, required: true
  attr :title, :any, required: true
  attr :subtitle, :any, default: nil
  attr :class, :any, default: []
  attr :body_class, :any, default: []
  attr :right_icon, :string, default: "hero-chevron-right"
  attr :right_icon_class, :any, default: ["size-5", "text-secondary"]
  slot :right
  slot :inner_block

  def card_link(assigns) do
    ~H"""
    <.link
      navigate={@navigate}
      class={[
        "card bg-base-200 shadow-lg hover:shadow-xl hover:bg-base-300 transition-all cursor-pointer",
        "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-secondary/40",
        @class
      ]}
    >
      <div class={["card-body flex-row items-center justify-between gap-4", @body_class]}>
        <div class="min-w-0">
          <h2 class="card-title truncate">{@title}</h2>
          <p :if={not is_nil(@subtitle)} class="text-base-content/70 text-sm truncate">{@subtitle}</p>
          {render_slot(@inner_block)}
        </div>

        <div class="flex-none">
          <%= if @right != [] do %>
            {render_slot(@right)}
          <% else %>
            <.icon name={@right_icon} class={@right_icon_class} />
          <% end %>
        </div>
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

  @doc """
  Renders a DaisyUI dropdown menu.

  ## Examples

      <.dropdown id="user-menu">
        <:trigger>
          <.button variant="ghost">Options</.button>
        </:trigger>
        <:item phx-click="edit">Edit</:item>
        <:item phx-click="delete" class="text-error">Delete</:item>
      </.dropdown>
  """
  attr :id, :string, required: true
  attr :position, :atom, values: [:bottom, :bottom_end, :top, :left, :right], default: :bottom
  attr :class, :any, default: []
  attr :menu_class, :any, default: []

  slot :trigger, required: true
  slot :item
  slot :menu_content, doc: "Custom menu content instead of items"

  def dropdown(assigns) do
    ~H"""
    <div class={["dropdown", dropdown_position_class(@position), @class]}>
      <div tabindex="0" role="button">
        {render_slot(@trigger)}
      </div>
      <ul
        tabindex="0"
        class={[
          "dropdown-content z-20 menu p-2 shadow-lg bg-base-100 rounded-box w-52",
          @menu_class
        ]}
      >
        <%= if @menu_content != [] do %>
          {render_slot(@menu_content)}
        <% else %>
          <li :for={item <- @item}>
            <button type="button">
              {render_slot(item)}
            </button>
          </li>
        <% end %>
      </ul>
    </div>
    """
  end

  @doc """
  Renders a confirmation modal dialog.

  ## Examples

      <.confirm_modal
        :if={@confirm_modal == "delete"}
        title="Delete Item"
        message="Are you sure? This cannot be undone."
        on_confirm="confirm_action"
        on_cancel="hide_confirm"
        confirm_variant="error"
        confirm_text="Delete"
      />
  """
  attr :title, :string, default: "Confirm"
  attr :message, :string, required: true
  attr :on_confirm, :string, required: true
  attr :on_cancel, :string, required: true
  attr :confirm_text, :string, default: "Confirm"
  attr :cancel_text, :string, default: "Cancel"
  attr :confirm_variant, :string, values: ~w(primary error), default: "primary"

  def confirm_modal(assigns) do
    ~H"""
    <div class="modal modal-open">
      <div class="modal-box">
        <h3 class="font-bold text-lg mb-4">{@title}</h3>
        <p class="text-base-content/80">{@message}</p>
        <div class="modal-action">
          <.button type="button" phx-click={@on_cancel} variant="ghost">
            {@cancel_text}
          </.button>
          <.button type="button" phx-click={@on_confirm} variant={@confirm_variant}>
            {@confirm_text}
          </.button>
        </div>
      </div>
      <div class="modal-backdrop" phx-click={@on_cancel}></div>
    </div>
    """
  end

  defp dropdown_position_class(:bottom), do: "dropdown-bottom"
  defp dropdown_position_class(:bottom_end), do: "dropdown-bottom dropdown-end"
  defp dropdown_position_class(:top), do: "dropdown-top"
  defp dropdown_position_class(:left), do: "dropdown-left"
  defp dropdown_position_class(:right), do: "dropdown-right"

  defp max_width_class(:sm), do: "max-w-sm"
  defp max_width_class(:md), do: "max-w-md"
  defp max_width_class(:lg), do: "max-w-lg"
  defp max_width_class(:xl), do: "max-w-xl"
  defp max_width_class(:two_xl), do: "max-w-2xl"
  defp max_width_class(:four_xl), do: "max-w-4xl"
  defp max_width_class(:six_xl), do: "max-w-6xl"

  defp card_variant_class(:default), do: "bg-base-200 shadow-xl"
  defp card_variant_class(:danger), do: "bg-error/10 border border-error/30"
end
