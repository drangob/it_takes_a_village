defmodule ItTakesAVillageWeb.Router do
  use ItTakesAVillageWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {ItTakesAVillageWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :require_authenticated_user do
    plug ItTakesAVillageWeb.Plugs.ClerkAuth
  end

  # Unauthenticated routes
  scope "/", ItTakesAVillageWeb do
    pipe_through :browser

    # Auth routes (no auth required)
    get "/login", AuthController, :login
    get "/signup", AuthController, :signup
    get "/auth/complete", AuthController, :auth_complete
    get "/auth/signout", AuthController, :signout
    get "/auth/signout/complete", AuthController, :signout_complete

    get "/", PageController, :home
  end

  # Join family route - needs auth but allows users without families
  scope "/", ItTakesAVillageWeb do
    pipe_through [:browser, :require_authenticated_user]

    live_session :join_family,
      on_mount: {ItTakesAVillageWeb.LiveAuth, :require_authenticated_user},
      layout: {ItTakesAVillageWeb.Layouts, :app_authenticated} do
      live "/join/:token", Family.JoinLive, :join
    end
  end

  # Onboarding route - for users without a family
  scope "/app", ItTakesAVillageWeb do
    pipe_through [:browser, :require_authenticated_user]

    live_session :onboarding,
      on_mount: {ItTakesAVillageWeb.LiveAuth, :require_authenticated_user},
      layout: {ItTakesAVillageWeb.Layouts, :app_authenticated} do
      live "/onboarding", OnboardingLive, :index
    end
  end

  # Authenticated routes - requires family membership
  scope "/app", ItTakesAVillageWeb do
    pipe_through [:browser, :require_authenticated_user]

    live_session :authenticated_app,
      on_mount: [
        {ItTakesAVillageWeb.LiveAuth, :require_authenticated_with_family},
        {ItTakesAVillageWeb.LiveNav, :default}
      ],
      layout: {ItTakesAVillageWeb.Layouts, :app_authenticated} do
      live "/", Family.PickerLive, :rate

      # Family picker entrypoints (auto-redirect when user has one family)
      live "/family", Family.PickerLive, :details
      live "/family/rate", Family.PickerLive, :rate
      live "/family/shortlist", Family.PickerLive, :shortlist
      live "/family/finetune", Family.PickerLive, :finetune

      # Canonical family routes
      live "/families/:id", Family.DetailsLive, :index
      live "/families/:id/rate", Family.RateLive, :index
      live "/families/:id/rate/history", Family.RatingHistoryLive, :index
      live "/families/:id/shortlist", Family.ShortlistLive, :index
      live "/families/:id/finetune", Family.FinetuneLive, :index
    end
  end

  # Other scopes may use custom stacks.
  # scope "/api", ItTakesAVillageWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:it_takes_a_village, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: ItTakesAVillageWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
