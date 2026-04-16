defmodule ItTakesAVillageWeb.UIComponents do
  @moduledoc """
  App-specific UI components for shared Tailwind/daisyUI patterns.

  Keep these components small and declarative so templates stay consistent.
  """

  use Phoenix.Component
  use Gettext, backend: ItTakesAVillageWeb.Gettext

  alias Phoenix.LiveView.JS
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
    <div class={[
      "flex flex-col sm:flex-row sm:items-start sm:justify-between gap-4",
      @actions == [] && "sm:justify-start"
    ]}>
      <div class="min-w-0">
        <h1 class="text-3xl font-bold truncate">{@title}</h1>
        <p :if={not is_nil(@subtitle)} class="mt-1 text-base-content/70">{@subtitle}</p>
      </div>
      <div :if={@actions != []} class="flex-none flex items-center gap-2 flex-wrap">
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

  @doc """
  Renders a single-select dropdown to replace native select elements.

  ## Examples

      <.select_dropdown
        id="gender-filter"
        label="Gender"
        value={@filters.gender}
        options={[{"All", ""}, {"Male", "male"}, {"Female", "female"}]}
        on_change="filter_changed"
        value_key="gender"
      />
  """
  attr :id, :string, required: true
  attr :label, :string, default: nil
  attr :value, :any, required: true
  attr :options, :list, required: true, doc: "List of {label, value} tuples"
  attr :on_change, :string, required: true
  attr :value_key, :string, required: true, doc: "Key name for phx-value-*"
  attr :auto_close, :boolean, default: false, doc: "Auto-close dropdown after selection"
  attr :class, :any, default: []

  def select_dropdown(assigns) do
    selected_label =
      Enum.find_value(assigns.options, "Select...", fn {label, val} ->
        if to_string(val) == to_string(assigns.value), do: label
      end)

    assigns = assign(assigns, :selected_label, selected_label)

    ~H"""
    <div class={["fieldset mb-2", @class]}>
      <span :if={@label} class="label mb-1">{@label}</span>
      <div id={@id} class="dropdown dropdown-bottom w-full">
        <div
          tabindex="0"
          role="button"
          class={[
            "w-full input input-bordered flex items-center justify-between cursor-pointer",
            "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-secondary/40"
          ]}
        >
          <span class="truncate text-sm flex-1">{@selected_label}</span>
          <.icon name="hero-chevron-down" class="size-4 opacity-70 shrink-0" />
        </div>
        <ul
          tabindex="0"
          class="dropdown-content z-20 mt-2 menu p-2 w-full shadow-lg bg-base-100 rounded-box border border-base-300"
        >
          <li :for={{label, val} <- @options}>
            <button
              type="button"
              phx-click={JS.push(@on_change, value: %{key: @value_key, value: val})}
              onclick={@auto_close && "document.activeElement.blur()"}
              class={[to_string(val) == to_string(@value) && "bg-base-200 font-semibold"]}
            >
              {label}
            </button>
          </li>
        </ul>
      </div>
    </div>
    """
  end

  @doc """
  Renders a multi-select dropdown with checkboxes.

  ## Examples

      <.multi_select_dropdown
        id="groups-filter"
        label="Groups"
        options={@family.groups}
        selected={@selected_group_ids}
        option_label={& &1.name}
        option_value={& &1.id}
        field_name="filters[group_ids][]"
        on_select_all="select_all_groups"
        on_clear="clear_groups"
      />
  """
  attr :id, :string, required: true
  attr :label, :string, required: true
  attr :options, :list, required: true
  attr :selected, :any, required: true, doc: "MapSet of selected values"
  attr :option_label, :any, required: true, doc: "Function to get label from option"
  attr :option_value, :any, required: true, doc: "Function to get value from option"
  attr :field_name, :string, required: true
  attr :marker_field, :string, default: nil, doc: "Hidden field to detect empty selection"
  attr :on_select_all, :string, default: nil
  attr :on_clear, :string, default: nil
  attr :class, :any, default: []

  def multi_select_dropdown(assigns) do
    selected_labels =
      assigns.options
      |> Enum.filter(&MapSet.member?(assigns.selected, assigns.option_value.(&1)))
      |> Enum.map(&assigns.option_label.(&1))
      |> Enum.join(", ")

    display_text = if selected_labels == "", do: "None selected", else: selected_labels
    assigns = assign(assigns, :display_text, display_text)

    ~H"""
    <div class={["fieldset mb-2", @class]}>
      <span class="label mb-1">{@label}</span>
      <div class="dropdown dropdown-bottom w-full min-w-0">
        <div
          tabindex="0"
          role="button"
          class={[
            "w-full min-w-0 input input-bordered flex items-center justify-between cursor-pointer",
            "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-secondary/40"
          ]}
        >
          <span class="truncate text-sm flex-1 min-w-0">{@display_text}</span>
          <.icon name="hero-chevron-down" class="size-4 opacity-70 shrink-0" />
        </div>

        <div
          tabindex="0"
          class={[
            "dropdown-content z-20 mt-2 p-3 w-full max-w-full",
            "shadow-lg bg-base-100 rounded-2xl border border-base-300"
          ]}
        >
          <input :if={@marker_field} type="hidden" name={@marker_field} value="1" />

          <div class="max-h-64 overflow-auto space-y-2 pr-1">
            <label :for={opt <- @options} class="flex items-center gap-3 cursor-pointer select-none">
              <input
                type="checkbox"
                name={@field_name}
                value={@option_value.(opt)}
                checked={MapSet.member?(@selected, @option_value.(opt))}
                class="checkbox checkbox-sm"
              />
              <span class="flex-1 truncate text-sm">{@option_label.(opt)}</span>
            </label>
          </div>

          <div
            :if={@on_select_all || @on_clear}
            class="mt-3 pt-3 border-t border-base-300 flex items-center justify-between"
          >
            <.button
              :if={@on_select_all}
              type="button"
              phx-click={@on_select_all}
              variant="ghost"
              size="sm"
            >
              All
            </.button>
            <.button :if={@on_clear} type="button" phx-click={@on_clear} variant="ghost" size="sm">
              None
            </.button>
          </div>
        </div>
      </div>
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

  def gender_label(:male), do: "Boy"
  def gender_label(:female), do: "Girl"
  def gender_label(:neutral), do: "Neutral"
  def gender_label(_), do: "Unknown"
end
