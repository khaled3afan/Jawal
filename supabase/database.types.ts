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
      accessory_compatibility: {
        Row: {
          accessory_id: string
          phone_id: string
        }
        ComputedFields: never
        Insert: {
          accessory_id: string
          phone_id: string
        }
        Update: {
          accessory_id?: string
          phone_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "accessory_compatibility_accessory_id_fkey"
            columns: ["accessory_id"]
            isOneToOne: false
            referencedRelation: "products"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "accessory_compatibility_phone_id_fkey"
            columns: ["phone_id"]
            isOneToOne: false
            referencedRelation: "products"
            referencedColumns: ["id"]
          },
        ]
      }
      admin_audit_logs: {
        Row: {
          action: string
          actor_id: string | null
          created_at: string
          entity_id: string | null
          entity_table: string
          id: number
          new_data: Json | null
          old_data: Json | null
        }
        ComputedFields: never
        Insert: {
          action: string
          actor_id?: string | null
          created_at?: string
          entity_id?: string | null
          entity_table: string
          id?: never
          new_data?: Json | null
          old_data?: Json | null
        }
        Update: {
          action?: string
          actor_id?: string | null
          created_at?: string
          entity_id?: string | null
          entity_table?: string
          id?: never
          new_data?: Json | null
          old_data?: Json | null
        }
        Relationships: []
      }
      admin_order_notes: {
        Row: {
          created_at: string
          created_by: string
          id: string
          note: string
          order_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by: string
          id?: string
          note: string
          order_id: string
        }
        Update: {
          created_at?: string
          created_by?: string
          id?: string
          note?: string
          order_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "admin_order_notes_order_id_fkey"
            columns: ["order_id"]
            isOneToOne: false
            referencedRelation: "orders"
            referencedColumns: ["id"]
          },
        ]
      }
      admins: {
        Row: {
          created_at: string
          role: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          role?: string
          user_id: string
        }
        Update: {
          created_at?: string
          role?: string
          user_id?: string
        }
        Relationships: []
      }
      brands: {
        Row: {
          id: number
          logo_url: string | null
          name: string
          slug: string
          sort_order: number
        }
        ComputedFields: never
        Insert: {
          id?: never
          logo_url?: string | null
          name: string
          slug: string
          sort_order?: number
        }
        Update: {
          id?: never
          logo_url?: string | null
          name?: string
          slug?: string
          sort_order?: number
        }
        Relationships: []
      }
      categories: {
        Row: {
          id: number
          name_ar: string
          parent_id: number | null
          slug: string
          sort_order: number
        }
        ComputedFields: never
        Insert: {
          id?: never
          name_ar: string
          parent_id?: number | null
          slug: string
          sort_order?: number
        }
        Update: {
          id?: never
          name_ar?: string
          parent_id?: number | null
          slug?: string
          sort_order?: number
        }
        Relationships: [
          {
            foreignKeyName: "categories_parent_id_fkey"
            columns: ["parent_id"]
            isOneToOne: false
            referencedRelation: "categories"
            referencedColumns: ["id"]
          },
        ]
      }
      email_outbox: {
        Row: {
          attempts: number
          created_at: string
          entity_id: string
          event_type: string
          id: string
          last_attempt_at: string | null
          last_error: string | null
          next_attempt_at: string | null
          payload: NonNullable<Json>
          recipient: string
          resend_id: string | null
          sent_at: string | null
          status: string
        }
        ComputedFields: never
        Insert: {
          attempts?: number
          created_at?: string
          entity_id: string
          event_type: string
          id?: string
          last_attempt_at?: string | null
          last_error?: string | null
          next_attempt_at?: string | null
          payload?: NonNullable<Json>
          recipient: string
          resend_id?: string | null
          sent_at?: string | null
          status?: string
        }
        Update: {
          attempts?: number
          created_at?: string
          entity_id?: string
          event_type?: string
          id?: string
          last_attempt_at?: string | null
          last_error?: string | null
          next_attempt_at?: string | null
          payload?: NonNullable<Json>
          recipient?: string
          resend_id?: string | null
          sent_at?: string | null
          status?: string
        }
        Relationships: []
      }
      exchange_rates: {
        Row: {
          base_currency: string
          captured_at: string
          created_at: string
          id: string
          is_active: boolean
          is_demo: boolean
          quote_currency: string
          rate: number
          source: string
        }
        ComputedFields: never
        Insert: {
          base_currency: string
          captured_at: string
          created_at?: string
          id?: string
          is_active?: boolean
          is_demo?: boolean
          quote_currency: string
          rate: number
          source: string
        }
        Update: {
          base_currency?: string
          captured_at?: string
          created_at?: string
          id?: string
          is_active?: boolean
          is_demo?: boolean
          quote_currency?: string
          rate?: number
          source?: string
        }
        Relationships: []
      }
      governorates: {
        Row: {
          id: number
          name_ar: string
          name_en: string | null
        }
        ComputedFields: never
        Insert: {
          id?: never
          name_ar: string
          name_en?: string | null
        }
        Update: {
          id?: never
          name_ar?: string
          name_en?: string | null
        }
        Relationships: []
      }
      homepage_product_highlights: {
        Row: {
          created_at: string
          ends_at: string | null
          featured_badge: string
          featured_order: number
          is_active: boolean
          is_featured: boolean
          is_offer: boolean
          offer_badge: string
          offer_order: number
          product_id: string
          starts_at: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          ends_at?: string | null
          featured_badge?: string
          featured_order?: number
          is_active?: boolean
          is_featured?: boolean
          is_offer?: boolean
          offer_badge?: string
          offer_order?: number
          product_id: string
          starts_at?: string | null
          updated_at?: string
        }
        Update: {
          created_at?: string
          ends_at?: string | null
          featured_badge?: string
          featured_order?: number
          is_active?: boolean
          is_featured?: boolean
          is_offer?: boolean
          offer_badge?: string
          offer_order?: number
          product_id?: string
          starts_at?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "homepage_product_highlights_product_id_fkey"
            columns: ["product_id"]
            isOneToOne: true
            referencedRelation: "products"
            referencedColumns: ["id"]
          },
        ]
      }
      merchant_applications: {
        Row: {
          address: string | null
          admin_note: string | null
          city: string | null
          contact_phone: string
          created_at: string
          description: string | null
          governorate_id: number | null
          id: string
          requested_shop_name: string
          reviewed_at: string | null
          reviewed_by: string | null
          status: string
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          address?: string | null
          admin_note?: string | null
          city?: string | null
          contact_phone: string
          created_at?: string
          description?: string | null
          governorate_id?: number | null
          id?: string
          requested_shop_name: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
          updated_at?: string
          user_id: string
        }
        Update: {
          address?: string | null
          admin_note?: string | null
          city?: string | null
          contact_phone?: string
          created_at?: string
          description?: string | null
          governorate_id?: number | null
          id?: string
          requested_shop_name?: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
          updated_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "merchant_applications_governorate_id_fkey"
            columns: ["governorate_id"]
            isOneToOne: false
            referencedRelation: "governorates"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "merchant_applications_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      merchant_trial_claims: {
        Row: {
          claimed_at: string
          owner_id: string
          root_shop_id: string
          trial_ends_at: string
          trial_starts_at: string
        }
        ComputedFields: never
        Insert: {
          claimed_at?: string
          owner_id: string
          root_shop_id: string
          trial_ends_at: string
          trial_starts_at: string
        }
        Update: {
          claimed_at?: string
          owner_id?: string
          root_shop_id?: string
          trial_ends_at?: string
          trial_starts_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "merchant_trial_claims_root_shop_id_fkey"
            columns: ["root_shop_id"]
            isOneToOne: true
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
        ]
      }
      mobile_operators: {
        Row: {
          created_at: string
          id: string
          is_active: boolean
          is_demo: boolean
          logo_url: string | null
          name: string
          slug: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          is_active?: boolean
          is_demo?: boolean
          logo_url?: string | null
          name: string
          slug: string
          updated_at?: string
        }
        Update: {
          created_at?: string
          id?: string
          is_active?: boolean
          is_demo?: boolean
          logo_url?: string | null
          name?: string
          slug?: string
          updated_at?: string
        }
        Relationships: []
      }
      operator_services: {
        Row: {
          activation_code: string | null
          activation_message: string | null
          activation_method: string
          activation_target: string | null
          created_at: string
          description: string | null
          duration_tag: string
          id: string
          is_demo: boolean
          is_published: boolean
          operator_id: string
          price_amount: number | null
          price_currency: string | null
          service_category: string
          service_type: string
          source_url: string | null
          title: string
          updated_at: string
          validity: string | null
          verified_at: string | null
        }
        ComputedFields: never
        Insert: {
          activation_code?: string | null
          activation_message?: string | null
          activation_method?: string
          activation_target?: string | null
          created_at?: string
          description?: string | null
          duration_tag?: string
          id?: string
          is_demo?: boolean
          is_published?: boolean
          operator_id: string
          price_amount?: number | null
          price_currency?: string | null
          service_category?: string
          service_type: string
          source_url?: string | null
          title: string
          updated_at?: string
          validity?: string | null
          verified_at?: string | null
        }
        Update: {
          activation_code?: string | null
          activation_message?: string | null
          activation_method?: string
          activation_target?: string | null
          created_at?: string
          description?: string | null
          duration_tag?: string
          id?: string
          is_demo?: boolean
          is_published?: boolean
          operator_id?: string
          price_amount?: number | null
          price_currency?: string | null
          service_category?: string
          service_type?: string
          source_url?: string | null
          title?: string
          updated_at?: string
          validity?: string | null
          verified_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "operator_services_operator_id_fkey"
            columns: ["operator_id"]
            isOneToOne: false
            referencedRelation: "mobile_operators"
            referencedColumns: ["id"]
          },
        ]
      }
      order_items: {
        Row: {
          created_at: string
          id: string
          line_total_usd: number
          offer_id: string | null
          order_id: string
          product_id: string | null
          product_name: string
          quantity: number
          unit_price_usd: number
          variant_id: string | null
          variant_label: string | null
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          line_total_usd: number
          offer_id?: string | null
          order_id: string
          product_id?: string | null
          product_name: string
          quantity: number
          unit_price_usd: number
          variant_id?: string | null
          variant_label?: string | null
        }
        Update: {
          created_at?: string
          id?: string
          line_total_usd?: number
          offer_id?: string | null
          order_id?: string
          product_id?: string | null
          product_name?: string
          quantity?: number
          unit_price_usd?: number
          variant_id?: string | null
          variant_label?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "order_items_offer_id_fkey"
            columns: ["offer_id"]
            isOneToOne: false
            referencedRelation: "shop_products"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "order_items_order_id_fkey"
            columns: ["order_id"]
            isOneToOne: false
            referencedRelation: "orders"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "order_items_product_id_fkey"
            columns: ["product_id"]
            isOneToOne: false
            referencedRelation: "products"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "order_items_variant_id_fkey"
            columns: ["variant_id"]
            isOneToOne: false
            referencedRelation: "product_variants"
            referencedColumns: ["id"]
          },
        ]
      }
      order_status_history: {
        Row: {
          changed_by: string | null
          created_at: string
          id: string
          new_status: string
          note: string | null
          old_status: string | null
          order_id: string
        }
        ComputedFields: never
        Insert: {
          changed_by?: string | null
          created_at?: string
          id?: string
          new_status: string
          note?: string | null
          old_status?: string | null
          order_id: string
        }
        Update: {
          changed_by?: string | null
          created_at?: string
          id?: string
          new_status?: string
          note?: string | null
          old_status?: string | null
          order_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "order_status_history_order_id_fkey"
            columns: ["order_id"]
            isOneToOne: false
            referencedRelation: "orders"
            referencedColumns: ["id"]
          },
        ]
      }
      orders: {
        Row: {
          buyer_id: string
          created_at: string
          customer_name: string
          customer_note: string | null
          customer_phone: string
          id: string
          merchant_note: string | null
          order_code: string
          seller_id: string
          shop_id: string
          status: string
          status_updated_at: string
          total_usd: number
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          buyer_id: string
          created_at?: string
          customer_name: string
          customer_note?: string | null
          customer_phone: string
          id?: string
          merchant_note?: string | null
          order_code?: string
          seller_id: string
          shop_id: string
          status?: string
          status_updated_at?: string
          total_usd: number
          updated_at?: string
        }
        Update: {
          buyer_id?: string
          created_at?: string
          customer_name?: string
          customer_note?: string | null
          customer_phone?: string
          id?: string
          merchant_note?: string | null
          order_code?: string
          seller_id?: string
          shop_id?: string
          status?: string
          status_updated_at?: string
          total_usd?: number
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "orders_shop_id_fkey"
            columns: ["shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
        ]
      }
      product_images: {
        Row: {
          alt_text: string | null
          created_at: string
          id: string
          image_url: string
          product_id: string
          sort_order: number
          storage_path: string | null
        }
        ComputedFields: never
        Insert: {
          alt_text?: string | null
          created_at?: string
          id?: string
          image_url: string
          product_id: string
          sort_order?: number
          storage_path?: string | null
        }
        Update: {
          alt_text?: string | null
          created_at?: string
          id?: string
          image_url?: string
          product_id?: string
          sort_order?: number
          storage_path?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "product_images_product_id_fkey"
            columns: ["product_id"]
            isOneToOne: false
            referencedRelation: "products"
            referencedColumns: ["id"]
          },
        ]
      }
      product_requests: {
        Row: {
          admin_note: string | null
          brand_name: string | null
          category_id: number | null
          created_at: string
          details: string | null
          id: string
          image_url: string | null
          product_id: string | null
          product_name: string
          requested_by: string
          reviewed_at: string | null
          shop_id: string | null
          status: Database["public"]["Enums"]["request_status"]
        }
        ComputedFields: never
        Insert: {
          admin_note?: string | null
          brand_name?: string | null
          category_id?: number | null
          created_at?: string
          details?: string | null
          id?: string
          image_url?: string | null
          product_id?: string | null
          product_name: string
          requested_by: string
          reviewed_at?: string | null
          shop_id?: string | null
          status?: Database["public"]["Enums"]["request_status"]
        }
        Update: {
          admin_note?: string | null
          brand_name?: string | null
          category_id?: number | null
          created_at?: string
          details?: string | null
          id?: string
          image_url?: string | null
          product_id?: string | null
          product_name?: string
          requested_by?: string
          reviewed_at?: string | null
          shop_id?: string | null
          status?: Database["public"]["Enums"]["request_status"]
        }
        Relationships: [
          {
            foreignKeyName: "product_requests_category_id_fkey"
            columns: ["category_id"]
            isOneToOne: false
            referencedRelation: "categories"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "product_requests_product_id_fkey"
            columns: ["product_id"]
            isOneToOne: false
            referencedRelation: "products"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "product_requests_shop_id_fkey"
            columns: ["shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
        ]
      }
      product_shop_review_reports: {
        Row: {
          admin_note: string | null
          created_at: string
          details: string | null
          id: string
          reason: string
          reporter_id: string
          review_id: string
          reviewed_at: string | null
          reviewed_by: string | null
          status: string
        }
        ComputedFields: never
        Insert: {
          admin_note?: string | null
          created_at?: string
          details?: string | null
          id?: string
          reason: string
          reporter_id: string
          review_id: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
        }
        Update: {
          admin_note?: string | null
          created_at?: string
          details?: string | null
          id?: string
          reason?: string
          reporter_id?: string
          review_id?: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
        }
        Relationships: [
          {
            foreignKeyName: "product_shop_review_reports_review_id_fkey"
            columns: ["review_id"]
            isOneToOne: false
            referencedRelation: "product_shop_reviews"
            referencedColumns: ["id"]
          },
        ]
      }
      product_shop_reviews: {
        Row: {
          comment: string | null
          created_at: string
          id: string
          moderated_at: string | null
          moderated_by: string | null
          moderation_note: string | null
          moderation_status: string
          order_id: string
          order_item_id: string | null
          product_id: string | null
          rating: number
          reviewer_id: string
          shop_id: string
        }
        ComputedFields: never
        Insert: {
          comment?: string | null
          created_at?: string
          id?: string
          moderated_at?: string | null
          moderated_by?: string | null
          moderation_note?: string | null
          moderation_status?: string
          order_id: string
          order_item_id?: string | null
          product_id?: string | null
          rating: number
          reviewer_id: string
          shop_id: string
        }
        Update: {
          comment?: string | null
          created_at?: string
          id?: string
          moderated_at?: string | null
          moderated_by?: string | null
          moderation_note?: string | null
          moderation_status?: string
          order_id?: string
          order_item_id?: string | null
          product_id?: string | null
          rating?: number
          reviewer_id?: string
          shop_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "product_shop_reviews_order_id_fkey"
            columns: ["order_id"]
            isOneToOne: false
            referencedRelation: "orders"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "product_shop_reviews_order_item_id_fkey"
            columns: ["order_item_id"]
            isOneToOne: false
            referencedRelation: "order_items"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "product_shop_reviews_product_id_fkey"
            columns: ["product_id"]
            isOneToOne: false
            referencedRelation: "products"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "product_shop_reviews_shop_id_fkey"
            columns: ["shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
        ]
      }
      product_variants: {
        Row: {
          color: string | null
          id: string
          label: string
          product_id: string
          ram_gb: number | null
          storage_gb: number | null
        }
        ComputedFields: never
        Insert: {
          color?: string | null
          id?: string
          label: string
          product_id: string
          ram_gb?: number | null
          storage_gb?: number | null
        }
        Update: {
          color?: string | null
          id?: string
          label?: string
          product_id?: string
          ram_gb?: number | null
          storage_gb?: number | null
        }
        Relationships: [
          {
            foreignKeyName: "product_variants_product_id_fkey"
            columns: ["product_id"]
            isOneToOne: false
            referencedRelation: "products"
            referencedColumns: ["id"]
          },
        ]
      }
      products: {
        Row: {
          brand_id: number | null
          category_id: number
          created_at: string
          created_by: string | null
          description: string | null
          id: string
          image_url: string | null
          model: string | null
          name: string
          release_year: number | null
          specs: NonNullable<Json>
          status: Database["public"]["Enums"]["product_status"]
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          brand_id?: number | null
          category_id: number
          created_at?: string
          created_by?: string | null
          description?: string | null
          id?: string
          image_url?: string | null
          model?: string | null
          name: string
          release_year?: number | null
          specs?: NonNullable<Json>
          status?: Database["public"]["Enums"]["product_status"]
          updated_at?: string
        }
        Update: {
          brand_id?: number | null
          category_id?: number
          created_at?: string
          created_by?: string | null
          description?: string | null
          id?: string
          image_url?: string | null
          model?: string | null
          name?: string
          release_year?: number | null
          specs?: NonNullable<Json>
          status?: Database["public"]["Enums"]["product_status"]
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "products_brand_id_fkey"
            columns: ["brand_id"]
            isOneToOne: false
            referencedRelation: "brands"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "products_category_id_fkey"
            columns: ["category_id"]
            isOneToOne: false
            referencedRelation: "categories"
            referencedColumns: ["id"]
          },
        ]
      }
      profiles: {
        Row: {
          account_type: string
          created_at: string
          display_name: string | null
          governorate_id: number | null
          id: string
          phone: string | null
          preferred_area_id: string | null
          preferred_currency: string
          preferred_latitude: number | null
          preferred_location_label: string | null
          preferred_location_source: string | null
          preferred_longitude: number | null
        }
        ComputedFields: never
        Insert: {
          account_type?: string
          created_at?: string
          display_name?: string | null
          governorate_id?: number | null
          id: string
          phone?: string | null
          preferred_area_id?: string | null
          preferred_currency?: string
          preferred_latitude?: number | null
          preferred_location_label?: string | null
          preferred_location_source?: string | null
          preferred_longitude?: number | null
        }
        Update: {
          account_type?: string
          created_at?: string
          display_name?: string | null
          governorate_id?: number | null
          id?: string
          phone?: string | null
          preferred_area_id?: string | null
          preferred_currency?: string
          preferred_latitude?: number | null
          preferred_location_label?: string | null
          preferred_location_source?: string | null
          preferred_longitude?: number | null
        }
        Relationships: [
          {
            foreignKeyName: "profiles_governorate_id_fkey"
            columns: ["governorate_id"]
            isOneToOne: false
            referencedRelation: "governorates"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "profiles_preferred_area_id_fkey"
            columns: ["preferred_area_id"]
            isOneToOne: false
            referencedRelation: "syrian_admin_areas"
            referencedColumns: ["id"]
          },
        ]
      }
      shop_branch_requests: {
        Row: {
          address: string
          admin_note: string | null
          area: string | null
          city: string
          created_at: string
          created_shop_id: string | null
          description: string | null
          governorate_id: number
          id: string
          location: unknown
          owner_id: string
          phone: string | null
          reviewed_at: string | null
          reviewed_by: string | null
          root_shop_id: string
          status: string
          updated_at: string
          whatsapp: string | null
        }
        ComputedFields: never
        Insert: {
          address: string
          admin_note?: string | null
          area?: string | null
          city: string
          created_at?: string
          created_shop_id?: string | null
          description?: string | null
          governorate_id: number
          id?: string
          location: unknown
          owner_id: string
          phone?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          root_shop_id: string
          status?: string
          updated_at?: string
          whatsapp?: string | null
        }
        Update: {
          address?: string
          admin_note?: string | null
          area?: string | null
          city?: string
          created_at?: string
          created_shop_id?: string | null
          description?: string | null
          governorate_id?: number
          id?: string
          location?: unknown
          owner_id?: string
          phone?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          root_shop_id?: string
          status?: string
          updated_at?: string
          whatsapp?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "shop_branch_requests_created_shop_id_fkey"
            columns: ["created_shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "shop_branch_requests_governorate_id_fkey"
            columns: ["governorate_id"]
            isOneToOne: false
            referencedRelation: "governorates"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "shop_branch_requests_root_shop_id_fkey"
            columns: ["root_shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
        ]
      }
      shop_contacts: {
        Row: {
          created_at: string
          id: string
          is_primary: boolean
          shop_id: string
          type: string
          value: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          is_primary?: boolean
          shop_id: string
          type: string
          value: string
        }
        Update: {
          created_at?: string
          id?: string
          is_primary?: boolean
          shop_id?: string
          type?: string
          value?: string
        }
        Relationships: [
          {
            foreignKeyName: "shop_contacts_shop_id_fkey"
            columns: ["shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
        ]
      }
      shop_products: {
        Row: {
          availability: Database["public"]["Enums"]["availability_status"]
          condition: Database["public"]["Enums"]["item_condition"]
          created_at: string
          currency: string
          entered_currency: string | null
          entered_price: number | null
          exchange_rate: number | null
          exchange_rate_at: string | null
          exchange_rate_source: string | null
          id: string
          is_active: boolean
          note: string | null
          price: number
          price_updated_at: string
          product_id: string
          shop_id: string
          updated_at: string
          variant_id: string | null
        }
        ComputedFields: never
        Insert: {
          availability?: Database["public"]["Enums"]["availability_status"]
          condition?: Database["public"]["Enums"]["item_condition"]
          created_at?: string
          currency?: string
          entered_currency?: string | null
          entered_price?: number | null
          exchange_rate?: number | null
          exchange_rate_at?: string | null
          exchange_rate_source?: string | null
          id?: string
          is_active?: boolean
          note?: string | null
          price: number
          price_updated_at?: string
          product_id: string
          shop_id: string
          updated_at?: string
          variant_id?: string | null
        }
        Update: {
          availability?: Database["public"]["Enums"]["availability_status"]
          condition?: Database["public"]["Enums"]["item_condition"]
          created_at?: string
          currency?: string
          entered_currency?: string | null
          entered_price?: number | null
          exchange_rate?: number | null
          exchange_rate_at?: string | null
          exchange_rate_source?: string | null
          id?: string
          is_active?: boolean
          note?: string | null
          price?: number
          price_updated_at?: string
          product_id?: string
          shop_id?: string
          updated_at?: string
          variant_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "shop_products_product_id_fkey"
            columns: ["product_id"]
            isOneToOne: false
            referencedRelation: "products"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "shop_products_shop_id_fkey"
            columns: ["shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "shop_products_variant_id_product_id_fkey"
            columns: ["variant_id", "product_id"]
            isOneToOne: false
            referencedRelation: "product_variants"
            referencedColumns: ["id", "product_id"]
          },
        ]
      }
      shop_subscriptions: {
        Row: {
          admin_note: string | null
          created_at: string
          created_by: string | null
          ends_at: string
          id: string
          is_current: boolean
          owner_id: string
          plan_code: string
          root_shop_id: string
          starts_at: string
          status: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          admin_note?: string | null
          created_at?: string
          created_by?: string | null
          ends_at: string
          id?: string
          is_current?: boolean
          owner_id: string
          plan_code: string
          root_shop_id: string
          starts_at: string
          status: string
          updated_at?: string
        }
        Update: {
          admin_note?: string | null
          created_at?: string
          created_by?: string | null
          ends_at?: string
          id?: string
          is_current?: boolean
          owner_id?: string
          plan_code?: string
          root_shop_id?: string
          starts_at?: string
          status?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "shop_subscriptions_root_shop_id_fkey"
            columns: ["root_shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
        ]
      }
      shops: {
        Row: {
          address: string | null
          area: string | null
          city: string | null
          created_at: string
          description: string | null
          governorate_id: number | null
          id: string
          is_demo: boolean
          is_verified: boolean
          location: unknown
          logo_url: string | null
          name: string
          opening_hours: Json | null
          owner_id: string
          parent_shop_id: string | null
          root_shop_id: string
          status: Database["public"]["Enums"]["shop_status"]
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          address?: string | null
          area?: string | null
          city?: string | null
          created_at?: string
          description?: string | null
          governorate_id?: number | null
          id?: string
          is_demo?: boolean
          is_verified?: boolean
          location?: unknown
          logo_url?: string | null
          name: string
          opening_hours?: Json | null
          owner_id: string
          parent_shop_id?: string | null
          root_shop_id: string
          status?: Database["public"]["Enums"]["shop_status"]
          updated_at?: string
        }
        Update: {
          address?: string | null
          area?: string | null
          city?: string | null
          created_at?: string
          description?: string | null
          governorate_id?: number | null
          id?: string
          is_demo?: boolean
          is_verified?: boolean
          location?: unknown
          logo_url?: string | null
          name?: string
          opening_hours?: Json | null
          owner_id?: string
          parent_shop_id?: string | null
          root_shop_id?: string
          status?: Database["public"]["Enums"]["shop_status"]
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "shops_governorate_id_fkey"
            columns: ["governorate_id"]
            isOneToOne: false
            referencedRelation: "governorates"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "shops_parent_shop_id_fkey"
            columns: ["parent_shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "shops_root_shop_id_fkey"
            columns: ["root_shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
        ]
      }
      subscription_payment_requests: {
        Row: {
          admin_note: string | null
          amount_syp: number | null
          created_at: string
          id: string
          instructions_snapshot: string | null
          owner_id: string
          payment_method: string
          plan_code: string
          reviewed_at: string | null
          reviewed_by: string | null
          root_shop_id: string
          status: string
          subscription_id: string | null
          transaction_reference: string | null
          updated_at: string
          wallet_name_snapshot: string | null
          wallet_number_snapshot: string | null
          whatsapp_number_snapshot: string | null
        }
        ComputedFields: never
        Insert: {
          admin_note?: string | null
          amount_syp?: number | null
          created_at?: string
          id?: string
          instructions_snapshot?: string | null
          owner_id: string
          payment_method: string
          plan_code: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          root_shop_id: string
          status: string
          subscription_id?: string | null
          transaction_reference?: string | null
          updated_at?: string
          wallet_name_snapshot?: string | null
          wallet_number_snapshot?: string | null
          whatsapp_number_snapshot?: string | null
        }
        Update: {
          admin_note?: string | null
          amount_syp?: number | null
          created_at?: string
          id?: string
          instructions_snapshot?: string | null
          owner_id?: string
          payment_method?: string
          plan_code?: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          root_shop_id?: string
          status?: string
          subscription_id?: string | null
          transaction_reference?: string | null
          updated_at?: string
          wallet_name_snapshot?: string | null
          wallet_number_snapshot?: string | null
          whatsapp_number_snapshot?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "subscription_payment_requests_root_shop_id_fkey"
            columns: ["root_shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "subscription_payment_requests_subscription_id_fkey"
            columns: ["subscription_id"]
            isOneToOne: false
            referencedRelation: "shop_subscriptions"
            referencedColumns: ["id"]
          },
        ]
      }
      subscription_payment_settings: {
        Row: {
          id: number
          monthly_price_syp: number | null
          shamcash_account_name: string | null
          shamcash_enabled: boolean
          shamcash_wallet_number: string | null
          transfer_instructions: string | null
          updated_at: string
          updated_by: string | null
          whatsapp_enabled: boolean
          whatsapp_number: string | null
          yearly_price_syp: number | null
        }
        ComputedFields: never
        Insert: {
          id?: number
          monthly_price_syp?: number | null
          shamcash_account_name?: string | null
          shamcash_enabled?: boolean
          shamcash_wallet_number?: string | null
          transfer_instructions?: string | null
          updated_at?: string
          updated_by?: string | null
          whatsapp_enabled?: boolean
          whatsapp_number?: string | null
          yearly_price_syp?: number | null
        }
        Update: {
          id?: number
          monthly_price_syp?: number | null
          shamcash_account_name?: string | null
          shamcash_enabled?: boolean
          shamcash_wallet_number?: string | null
          transfer_instructions?: string | null
          updated_at?: string
          updated_by?: string | null
          whatsapp_enabled?: boolean
          whatsapp_number?: string | null
          yearly_price_syp?: number | null
        }
        Relationships: []
      }
      syrian_admin_areas: {
        Row: {
          aliases: NonNullable<Json>
          created_at: string
          governorate_id: number
          id: string
          latitude: number
          level: string
          longitude: number
          name_ar: string
          name_en: string
          parent_id: string | null
          source_version: string
        }
        ComputedFields: never
        Insert: {
          aliases?: NonNullable<Json>
          created_at?: string
          governorate_id: number
          id: string
          latitude: number
          level: string
          longitude: number
          name_ar: string
          name_en: string
          parent_id?: string | null
          source_version: string
        }
        Update: {
          aliases?: NonNullable<Json>
          created_at?: string
          governorate_id?: number
          id?: string
          latitude?: number
          level?: string
          longitude?: number
          name_ar?: string
          name_en?: string
          parent_id?: string | null
          source_version?: string
        }
        Relationships: [
          {
            foreignKeyName: "syrian_admin_areas_governorate_id_fkey"
            columns: ["governorate_id"]
            isOneToOne: false
            referencedRelation: "governorates"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "syrian_admin_areas_parent_id_fkey"
            columns: ["parent_id"]
            isOneToOne: false
            referencedRelation: "syrian_admin_areas"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      admin_activate_shop_subscription: {
        Args: {
          p_admin_note?: string
          p_plan_code: string
          p_root_shop_id: string
        }
        Returns: string
      }
      admin_add_admin_by_email: { Args: { p_email: string }; Returns: string }
      admin_get_profiles_for_users: {
        Args: { p_user_ids: string[] }
        Returns: {
          display_name: string
          id: string
          phone: string
        }[]
      }
      admin_list_admins: {
        Args: Record<PropertyKey, never>
        Returns: {
          created_at: string
          display_name: string
          email: string
          role: string
          user_id: string
        }[]
      }
      admin_list_merchants: {
        Args: Record<PropertyKey, never>
        Returns: {
          created_at: string
          display_name: string
          phone: string
          shops_count: number
          user_id: string
        }[]
      }
      admin_list_reviews: {
        Args: Record<PropertyKey, never>
        Returns: {
          comment: string
          created_at: string
          id: string
          moderation_note: string
          moderation_status: string
          order_id: string
          product_id: string
          product_name: string
          rating: number
          reviewer_id: string
          shop_id: string
          shop_name: string
        }[]
      }
      admin_remove_admin: { Args: { p_user_id: string }; Returns: boolean }
      admin_review_merchant_application: {
        Args: {
          p_action: string
          p_admin_note?: string
          p_application_id: string
        }
        Returns: {
          application_id: string
          application_status: string
          merchant_user_id: string
        }[]
      }
      admin_review_product_request: {
        Args: {
          p_action: string
          p_admin_note?: string
          p_category_id?: number
          p_request_id: string
        }
        Returns: {
          product_id: string
          request_id: string
          status: Database["public"]["Enums"]["request_status"]
        }[]
      }
      admin_review_review_report: {
        Args: { p_action: string; p_admin_note?: string; p_report_id: string }
        Returns: undefined
      }
      admin_review_shop_branch_request: {
        Args: { p_action: string; p_admin_note?: string; p_request_id: string }
        Returns: {
          created_shop_id: string
          request_id: string
          status: string
        }[]
      }
      admin_review_subscription_payment_request: {
        Args: { p_action: string; p_admin_note?: string; p_request_id: string }
        Returns: string
      }
      admin_search_users: {
        Args: { p_email: string }
        Returns: {
          account_type: string
          display_name: string
          email: string
          user_id: string
        }[]
      }
      admin_set_review_moderation: {
        Args: { p_note?: string; p_review_id: string; p_status: string }
        Returns: undefined
      }
      admin_set_usd_syp_rate: {
        Args: { p_captured_at: string; p_rate: number; p_source: string }
        Returns: string
      }
      admin_update_shop_order: {
        Args: { p_action: string; p_admin_note?: string; p_order_id: string }
        Returns: undefined
      }
      customer_cancel_shop_order: {
        Args: { p_order_id: string }
        Returns: undefined
      }
      get_homepage_products: {
        Args: { p_category_ids: number[]; p_limit?: number }
        Returns: {
          brand_name: string
          category_id: number
          category_name: string
          image_url: string
          min_price_usd: number
          model: string
          name: string
          offers_count: number
          product_id: string
        }[]
      }
      get_my_order_reviews: {
        Args: { p_order_ids: string[] }
        Returns: {
          order_id: string
          order_item_id: string
          product_id: string
          rating: number
        }[]
      }
      get_nearby_offers: {
        Args: {
          p_condition?: Database["public"]["Enums"]["item_condition"]
          p_currency?: string
          p_in_stock_only?: boolean
          p_lat?: number
          p_limit?: number
          p_lng?: number
          p_max_price?: number
          p_min_price?: number
          p_offset?: number
          p_product_id: string
          p_radius_km?: number
          p_sort?: string
        }
        Returns: {
          availability: Database["public"]["Enums"]["availability_status"]
          condition: Database["public"]["Enums"]["item_condition"]
          currency: string
          distance_km: number
          is_verified: boolean
          offer_id: string
          price: number
          price_updated_at: string
          primary_phone: string
          shop_id: string
          shop_lat: number
          shop_lng: number
          shop_logo_url: string
          shop_name: string
          variant_id: string
          variant_label: string
          whatsapp: string
        }[]
      }
      get_nearby_products: {
        Args: {
          p_brand_id?: number
          p_category_id?: number
          p_lat?: number
          p_limit?: number
          p_lng?: number
          p_offset?: number
          p_radius_km?: number
          p_search?: string
        }
        Returns: {
          brand_name: string
          category_id: number
          image_url: string
          min_price_syp: number
          min_price_usd: number
          name: string
          nearest_km: number
          offers_count: number
          product_id: string
        }[]
      }
      get_public_product_price_summaries: {
        Args: { p_product_ids: string[] }
        Returns: {
          min_price_usd: number
          offers_count: number
          product_id: string
        }[]
      }
      get_public_shop_directory: {
        Args: { p_lat?: number; p_lng?: number }
        Returns: {
          address: string
          area: string
          city: string
          description: string
          distance_km: number
          governorate_name: string
          is_verified: boolean
          lat: number
          lng: number
          logo_url: string
          name: string
          opening_hours: Json
          phone: string
          shop_id: string
          whatsapp: string
        }[]
      }
      is_current_user_admin: {
        Args: Record<PropertyKey, never>
        Returns: boolean
      }
      is_current_user_primary_admin: {
        Args: Record<PropertyKey, never>
        Returns: boolean
      }
      merchant_update_shop_order: {
        Args: {
          p_merchant_note?: string
          p_new_status: string
          p_order_id: string
        }
        Returns: undefined
      }
      place_shop_order: {
        Args: {
          p_customer_name?: string
          p_customer_note?: string
          p_customer_phone?: string
          p_offer_id: string
          p_quantity?: number
        }
        Returns: {
          order_code: string
          order_id: string
        }[]
      }
      submit_merchant_application: {
        Args: {
          p_address?: string
          p_city?: string
          p_contact_phone: string
          p_description?: string
          p_governorate_id?: number
          p_shop_name: string
        }
        Returns: string
      }
      submit_review_report: {
        Args: { p_details?: string; p_reason: string; p_review_id: string }
        Returns: string
      }
    }
    Enums: {
      availability_status: "in_stock" | "low_stock" | "out_of_stock"
      item_condition: "new" | "used" | "refurbished"
      product_status: "pending" | "approved" | "rejected"
      request_status: "pending" | "approved" | "rejected"
      shop_status: "active" | "suspended"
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
      availability_status: ["in_stock", "low_stock", "out_of_stock"],
      item_condition: ["new", "used", "refurbished"],
      product_status: ["pending", "approved", "rejected"],
      request_status: ["pending", "approved", "rejected"],
      shop_status: ["active", "suspended"],
    },
  },
} as const
