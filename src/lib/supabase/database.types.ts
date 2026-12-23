export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "17.1"
  }
  public: {
    Tables: {
      answers: {
        Row: {
          answer_text: string
          created_at: string
          id: string
          match_id: string
          match_player_id: string
          normalized_answer: string
          turn_number: number
        }
        ComputedFields: never
        Insert: {
          answer_text: string
          created_at?: string
          id?: string
          match_id: string
          match_player_id: string
          normalized_answer: string
          turn_number: number
        }
        Update: {
          answer_text?: string
          created_at?: string
          id?: string
          match_id?: string
          match_player_id?: string
          normalized_answer?: string
          turn_number?: number
        }
        Relationships: [
          {
            foreignKeyName: "answers_match_id_fkey"
            columns: ["match_id"]
            isOneToOne: false
            referencedRelation: "matches"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "answers_match_player_id_fkey"
            columns: ["match_player_id"]
            isOneToOne: false
            referencedRelation: "match_players"
            referencedColumns: ["id"]
          },
        ]
      }
      game_events: {
        Row: {
          actor_id: string | null
          created_at: string
          event_type: string
          id: number
          match_id: string | null
          payload: NonNullable<Json>
          room_id: string
        }
        ComputedFields: never
        Insert: {
          actor_id?: string | null
          created_at?: string
          event_type: string
          id?: never
          match_id?: string | null
          payload?: NonNullable<Json>
          room_id: string
        }
        Update: {
          actor_id?: string | null
          created_at?: string
          event_type?: string
          id?: never
          match_id?: string | null
          payload?: NonNullable<Json>
          room_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "game_events_actor_id_fkey"
            columns: ["actor_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "game_events_match_id_fkey"
            columns: ["match_id"]
            isOneToOne: false
            referencedRelation: "matches"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "game_events_room_id_fkey"
            columns: ["room_id"]
            isOneToOne: false
            referencedRelation: "rooms"
            referencedColumns: ["id"]
          },
        ]
      }
      game_topics: {
        Row: {
          category: string
          created_at: string
          id: string
          is_active: boolean
          prompt: string
        }
        ComputedFields: never
        Insert: {
          category: string
          created_at?: string
          id: string
          is_active?: boolean
          prompt: string
        }
        Update: {
          category?: string
          created_at?: string
          id?: string
          is_active?: boolean
          prompt?: string
        }
        Relationships: []
      }
      match_players: {
        Row: {
          eliminated_at: string | null
          id: string
          lives: number
          match_id: string
          score: number
          seat_index: number
          user_id: string
        }
        ComputedFields: never
        Insert: {
          eliminated_at?: string | null
          id?: string
          lives?: number
          match_id: string
          score?: number
          seat_index: number
          user_id: string
        }
        Update: {
          eliminated_at?: string | null
          id?: string
          lives?: number
          match_id?: string
          score?: number
          seat_index?: number
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "match_players_match_id_fkey"
            columns: ["match_id"]
            isOneToOne: false
            referencedRelation: "matches"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "match_players_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      matches: {
        Row: {
          created_at: string
          current_turn_index: number
          ended_at: string | null
          id: string
          match_number: number
          room_id: string
          started_at: string
          status: Database["public"]["Enums"]["match_status"]
          topic_id: string
          turn_deadline: string | null
          turn_number: number
          turn_seconds: number
          winner_id: string | null
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          current_turn_index?: number
          ended_at?: string | null
          id?: string
          match_number?: number
          room_id: string
          started_at?: string
          status?: Database["public"]["Enums"]["match_status"]
          topic_id: string
          turn_deadline?: string | null
          turn_number?: number
          turn_seconds: number
          winner_id?: string | null
        }
        Update: {
          created_at?: string
          current_turn_index?: number
          ended_at?: string | null
          id?: string
          match_number?: number
          room_id?: string
          started_at?: string
          status?: Database["public"]["Enums"]["match_status"]
          topic_id?: string
          turn_deadline?: string | null
          turn_number?: number
          turn_seconds?: number
          winner_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "matches_room_id_fkey"
            columns: ["room_id"]
            isOneToOne: false
            referencedRelation: "rooms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "matches_topic_id_fkey"
            columns: ["topic_id"]
            isOneToOne: false
            referencedRelation: "game_topics"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "matches_winner_id_fkey"
            columns: ["winner_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      profiles: {
        Row: {
          avatar_url: string | null
          created_at: string
          display_name: string
          id: string
          updated_at: string
          username: string | null
        }
        ComputedFields: never
        Insert: {
          avatar_url?: string | null
          created_at?: string
          display_name?: string
          id: string
          updated_at?: string
          username?: string | null
        }
        Update: {
          avatar_url?: string | null
          created_at?: string
          display_name?: string
          id?: string
          updated_at?: string
          username?: string | null
        }
        Relationships: []
      }
      room_players: {
        Row: {
          id: string
          is_connected: boolean
          is_ready: boolean
          joined_at: string
          last_seen_at: string
          role: Database["public"]["Enums"]["player_role"]
          room_id: string
          seat_index: number
          user_id: string
        }
        ComputedFields: never
        Insert: {
          id?: string
          is_connected?: boolean
          is_ready?: boolean
          joined_at?: string
          last_seen_at?: string
          role?: Database["public"]["Enums"]["player_role"]
          room_id: string
          seat_index: number
          user_id: string
        }
        Update: {
          id?: string
          is_connected?: boolean
          is_ready?: boolean
          joined_at?: string
          last_seen_at?: string
          role?: Database["public"]["Enums"]["player_role"]
          room_id?: string
          seat_index?: number
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "room_players_room_id_fkey"
            columns: ["room_id"]
            isOneToOne: false
            referencedRelation: "rooms"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "room_players_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      rooms: {
        Row: {
          code: string
          created_at: string
          host_id: string
          id: string
          max_players: number
          name: string
          status: Database["public"]["Enums"]["room_status"]
          turn_seconds: number
          updated_at: string
          visibility: Database["public"]["Enums"]["room_visibility"]
        }
        ComputedFields: never
        Insert: {
          code: string
          created_at?: string
          host_id: string
          id?: string
          max_players?: number
          name: string
          status?: Database["public"]["Enums"]["room_status"]
          turn_seconds?: number
          updated_at?: string
          visibility?: Database["public"]["Enums"]["room_visibility"]
        }
        Update: {
          code?: string
          created_at?: string
          host_id?: string
          id?: string
          max_players?: number
          name?: string
          status?: Database["public"]["Enums"]["room_status"]
          turn_seconds?: number
          updated_at?: string
          visibility?: Database["public"]["Enums"]["room_visibility"]
        }
        Relationships: [
          {
            foreignKeyName: "rooms_host_id_fkey"
            columns: ["host_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      _advance_turn: {
        Args: {
          p_actor: string
          p_event: string
          p_match_id: string
          p_payload?: Json
        }
        Returns: undefined
      }
      create_room: {
        Args: {
          p_max_players?: number
          p_name: string
          p_turn_seconds?: number
          p_visibility?: Database["public"]["Enums"]["room_visibility"]
        }
        Returns: Json
      }
      is_match_room_member: { Args: { p_match_id: string }; Returns: boolean }
      is_room_member: { Args: { p_room_id: string }; Returns: boolean }
      join_room: { Args: { p_code: string }; Returns: Json }
      leave_room: { Args: { p_room_id: string }; Returns: undefined }
      list_public_rooms: {
        Args: Record<PropertyKey, never>
        Returns: {
          code: string
          created_at: string
          host_id: string
          host_name: string
          id: string
          max_players: number
          name: string
          player_count: number
          turn_seconds: number
        }[]
      }
      reconnect_room: { Args: { p_room_id: string }; Returns: Json }
      resolve_timeout: { Args: { p_match_id: string }; Returns: Json }
      set_ready: {
        Args: { p_ready: boolean; p_room_id: string }
        Returns: undefined
      }
      start_match: { Args: { p_room_id: string }; Returns: string }
      submit_answer: {
        Args: { p_answer: string; p_match_id: string }
        Returns: Json
      }
    }
    Enums: {
      match_status: "active" | "finished" | "cancelled"
      player_role: "host" | "player"
      room_status: "waiting" | "in_progress" | "finished"
      room_visibility: "public" | "private"
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {
      match_status: ["active", "finished", "cancelled"],
      player_role: ["host", "player"],
      room_status: ["waiting", "in_progress", "finished"],
      room_visibility: ["public", "private"],
    },
  },
} as const
