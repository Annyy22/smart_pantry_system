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
    F[Cooking RPC]
  end

  R --> A
  R --> D
  R --> F
```

## Module mapping

| View | ViewModel | Repository operations | Supabase tables/services |
|---|---|---|---|
| Login, sign-up, reset password | `AuthViewModel` | `AuthRepository` | Supabase Auth, `profiles` |
| Home dashboard | `PantryViewModel`, `RecipeViewModel`, `ShoppingViewModel` | `SmartPantryRepository` | Status view, recipes, shopping list |
| Pantry and item form | `PantryViewModel` | Pantry CRUD | `pantries`, `pantry_items`, `pantry_items_with_status` |
| Recipe list and details | `RecipeViewModel` | Recipe read, cooking confirmation | `recipes`, `recipe_ingredients`, `confirm_cooking()` |
| Shopping list | `ShoppingViewModel` | Shopping CRUD and purchase state | `shopping_list` |
| Profile and preferences | `ProfileViewModel` | Profile read/update | `profiles` |
| Health dashboard | `HealthViewModel` | Health record CRUD and connection state | `health_records`, `health_connections` |

## CRUD ownership

Every user-owned query is filtered by the authenticated user ID. Database RLS independently enforces the same ownership boundary, preventing a modified client from reading or changing another user's data.
