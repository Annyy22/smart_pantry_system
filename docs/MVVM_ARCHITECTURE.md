# Smart Pantry MVVM Architecture

The implementation preserves one-way responsibility boundaries: Views render state and forward user actions; ViewModels manage screen state; repositories express domain operations; Supabase enforces persistence, authentication, transactions and row ownership.

```mermaid
flowchart LR
  subgraph UI[UI Layer]
    V[Flutter Views]
    VM[ViewModels / Provider]
    V <--> VM
  end

  subgraph DATA[Data Layer]
    R[Repositories]
    M[Models]
    VM --> R
    VM --> M
    R --> M
  end

  subgraph SERVICES[Backend Services]
    A[Supabase Auth]
    D[Postgres Data API]
    F[Secure RPCs]
    E[Edge Function]
  end

  R --> A
  R --> D
  R --> F
  R --> E
```

## Module mapping

| View | ViewModel | Repository operations | Supabase tables/services |
|---|---|---|---|
| Login, sign-up, reset password | `AuthViewModel` | `AuthRepository` | Supabase Auth, `profiles` |
| Home dashboard | `PantryViewModel`, `RecipeViewModel`, `ShoppingViewModel` | `SmartPantryRepository` | Status view, recipes, shopping list |
| Pantry and item form | `PantryViewModel` | Pantry CRUD | `pantries`, `pantry_items`, `pantry_items_with_status` |
| Recipe list and details | `RecipeViewModel` | Ranking, recipe read, shopping shortages, cooking confirmation | Recipes, weather, health, `generate_recipe_shopping_list()`, `confirm_cooking()` |
| Shopping list | `ShoppingViewModel` | Shopping CRUD, recipe association, purchase, move-to-pantry | `shopping_list`, `pantry_items` |
| Profile and preferences | `ProfileViewModel` | Profile read/update | `profiles` |
| Health dashboard | `HealthViewModel` | Permission-based import, record CRUD, connection state | Health Connect, `health_records`, `health_connections` |
| Notification centre | `NotificationViewModel` | Generate, list, and acknowledge alerts | `notifications`, `sync_expiry_notifications()` |

## CRUD ownership

Every user-owned query is filtered by the authenticated user ID. Database RLS independently enforces the same ownership boundary, preventing a modified client from reading or changing another user's data.
