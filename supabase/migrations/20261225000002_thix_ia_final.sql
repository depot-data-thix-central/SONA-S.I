CREATE EXTENSION IF NOT EXISTS vector WITH SCHEMA public;
CREATE FUNCTION public.match_document_chunks(query_embedding public.vector, p_project_code text, match_count integer DEFAULT 5) RETURNS TABLE(id uuid, document_id uuid, content text, similarity double precision)
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
begin
  return query
  select dc.id, dc.document_id, dc.content, 1 - (dc.embedding <=> query_embedding) as similarity
  from public.thix_document_chunks dc
  where dc.project_code = p_project_code
  order by dc.embedding <=> query_embedding
  limit match_count;
end;
$$;


ALTER FUNCTION public.match_document_chunks(query_embedding public.vector, p_project_code text, match_count integer) OWNER TO postgres;

--
-- Name: medicaments_proches(double precision, double precision, text, integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE TABLE public.ai_conversations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    patient_id uuid,
    title text,
    created_at timestamp with time zone DEFAULT now(),
    user_id uuid
);


ALTER TABLE public.ai_conversations OWNER TO postgres;

--
-- Name: ai_logs; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.ai_logs (
    id bigint NOT NULL,
    provider character varying(20) NOT NULL,
    request_type character varying(50) NOT NULL,
    request_json jsonb NOT NULL,
    response_json jsonb,
    tokens_used integer,
    cost_usd numeric(10,4),
    duration_ms integer,
    success boolean DEFAULT true NOT NULL,
    error_message text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT ai_logs_provider_check CHECK (((provider)::text = ANY ((ARRAY['tavily'::character varying, 'mistral'::character varying])::text[])))
);


ALTER TABLE public.ai_logs OWNER TO postgres;

--
-- Name: ai_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.ai_logs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.ai_logs_id_seq OWNER TO postgres;

--
-- Name: ai_logs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.ai_logs_id_seq OWNED BY public.ai_logs.id;


--
-- Name: ai_messages; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.ai_messages (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    conversation_id uuid,
    role text,
    content text,
    created_at timestamp with time zone DEFAULT now()
);


ALTER TABLE public.ai_messages OWNER TO postgres;

--
-- Name: app_policies; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.thix_ia_messages (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    session_id uuid NOT NULL,
    role text NOT NULL,
    content text NOT NULL,
    used_web_search boolean DEFAULT false,
    is_error boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT thix_ia_messages_role_check CHECK ((role = ANY (ARRAY['user'::text, 'ai'::text])))
);


ALTER TABLE public.thix_ia_messages OWNER TO postgres;

--
-- Name: thix_ia_sessions; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.thix_ia_sessions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    title text NOT NULL,
    created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL
);


ALTER TABLE public.thix_ia_sessions OWNER TO postgres;

--
-- Name: thix_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.ai_logs ALTER COLUMN id SET DEFAULT nextval('public.ai_logs_id_seq'::regclass);


--
-- Name: chat_metrics id; Type: DEFAULT; Schema: public; Owner: postgres
--

COPY public.ai_conversations (id, patient_id, title, created_at, user_id) FROM stdin;
8747f185-757e-4569-8e9b-e8ef064d8098	170a38cc-5efa-40f9-9908-5ebb289230df	Nouvelle discussion	2026-07-21 18:28:28.843989+00	\N
d15f8b10-89a3-40f6-ac1d-696e87d08f1f	b51850d1-64eb-40f2-97be-5afb84d670d7	Chat 29/7	2026-07-29 19:18:00.342806+00	\N
496ac834-f9ee-4958-935d-778d04e8fcf6	10444220-8afb-4057-9d6a-06f5233acd2e	Chat 1/8	2026-08-01 12:02:22.338163+00	\N
\.
COPY public.ai_logs (id, provider, request_type, request_json, response_json, tokens_used, cost_usd, duration_ms, success, error_message, created_at) FROM stdin;
\.
COPY public.ai_messages (id, conversation_id, role, content, created_at) FROM stdin;
e31fbeab-8a07-4b16-a957-862df402836c	8747f185-757e-4569-8e9b-e8ef064d8098	user	Je me sens pas bien 	2026-07-21 18:29:14.969505+00
8c90835c-134e-4564-8a3d-af85a0036750	8747f185-757e-4569-8e9b-e8ef064d8098	ia	Bonjour ! Je suis désolé d'apprendre que tu ne te sens pas bien. Peux-tu me décrire un peu plus ce que tu ressens ?\n\n- Où as-tu mal exactement ?\n- Depuis quand as-tu ces symptômes ?\n- As-tu d'autres signes comme de la fièvre, des vertiges, des nausées, ou autre chose ?\n\n*(Rappel : Si tu as une douleur forte dans la poitrine, des saignements importants pendant la grossesse, ou une tension artérielle très élevée (>160), c'est une URGENCE, appelle immédiatement le 15.)*\n\nInfo éducative uniquement, ne remplace pas l'avis de ton médecin traitant. **THIX ID**	2026-07-21 18:29:15.018202+00
47abfada-8676-45ae-99bd-ee2a1c88e632	8747f185-757e-4569-8e9b-e8ef064d8098	user	Je mal a la tete depuis le matin 	2026-07-21 18:31:29.107868+00
dc334803-4a2d-4d8f-b71e-6c5f63cf19ef	8747f185-757e-4569-8e9b-e8ef064d8098	ia	Bonjour ! Je suis désolé d'apprendre que tu as mal à la tête depuis ce matin.\n\nVoici quelques questions pour mieux comprendre :\n- Est-ce que la douleur est forte ou supportable ?\n- As-tu d'autres symptômes (nausées, vomissements, fièvre, troubles de la vision, faiblesse d'un côté du corps) ?\n- Est-ce que tu as pris un médicament (comme du paracétamol) ?\n- As-tu des antécédents de maux de tête fréquents ?\n\n**Pour l'instant**, voici quelques conseils simples :\n1. **Repos** : Essaie de te reposer dans un endroit calme et peu éclairé.\n2. **Hydratation** : Bois de l’eau, parfois la déshydratation cause des maux de tête.\n3. **Paracétamol** : Si tu n’as pas de contre-indication (allergie, maladie du foie), tu peux prendre du paracétamol (respecte la dose indiquée sur la notice).\n4. **Évite** : Café, alcool, écrans trop lumineux.\n\n⚠️ **Si la douleur devient très forte, s’accompagne de vomissements, de troubles de la parole ou de faiblesse d’un côté du corps, c’est une URGENCE** → Appelle le 15 ou rends-toi à l’hôpital.\n\n**Info éducative uniquement, ne remplace pas l’avis de ton médecin traitant.**\nTHIX ID	2026-07-21 18:31:29.145742+00
fccdd832-f06f-4ae3-bdca-e216fb736988	8747f185-757e-4569-8e9b-e8ef064d8098	user	Tu peux analyze mon dossier suivi grossess	2026-07-21 18:46:14.967604+00
9b990a26-323f-4d59-9f2f-ebaf67841d72	8747f185-757e-4569-8e9b-e8ef064d8098	ia	Bonjour ! Merci de partager ton dossier de suivi de grossesse avec moi.\n\nD’après ce que je vois :\n- **Consultations** : 1 (tu as déjà eu une consultation prénatale, c’est bien !)\n- **Examens** : Aucun enregistré pour l’instant (il faudra prévoir échographies, analyses de sang/urine, etc.)\n- **Traitements** : Aucun pour l’instant.\n\n### Points à vérifier ensemble :\n1. **Âge de la grossesse** : À combien de semaines es-tu ? (C’est important pour le suivi.)\n2. **Symptômes actuels** :\n   - As-tu des douleurs au ventre, des saignements, des maux de tête sévères, ou des gonflements anormaux ?\n   - Si **saignement abondant** ou **douleur thoracique** → **URGENCE** (Appelez le 15 ou rends-toi à l’hôpital immédiatement).\n3. **Antécédents** :\n   - As-tu des maladies (diabète, hypertension, etc.) ou des grossesses précédentes compliquées ?\n\n### Prochaines étapes recommandées :\n- **Prendre rendez-vous** pour :\n  - Une **échographie** (pour dater la grossesse et vérifier le bébé).\n  - Des **analyses** (sang, urine, VIH, syphilis, etc.).\n- **Vitamines** : Ton médecin peut te prescrire de l’acide folique ou du fer si besoin.\n\n### Info éducative :\n- **Alimentation** : Mange équilibré (fruits, légumes, protéines), bois beaucoup d’eau.\n- **Repos** : Évite les efforts intenses, dors sur le côté gauche si possible.\n- **Signes d’alerte** : Consulte en urgence si tu as de la fièvre, des contractions douloureuses, ou une baisse des mouvements du bébé.\n\n⚠️ **Rappel** : Ces infos sont **éducatives uniquement** et ne remplacent pas l’avis de ton médecin traitant. **THIX ID**	2026-07-21 18:46:15.03535+00
31d8e3ba-e374-4b4d-93b3-7fc752af1e54	8747f185-757e-4569-8e9b-e8ef064d8098	user	Tu aime la rDC?	2026-07-21 18:47:27.249394+00
5a917015-93f8-42d3-88a6-767f95476f98	8747f185-757e-4569-8e9b-e8ef064d8098	ia	Ah, la RDC ! *sourire* C'est un pays magnifique, avec des paysages à couper le souffle, une culture riche et des gens chaleureux. Les forêts du Congo, les chutes de la Lukaya, le fleuve Congo... et la musique, oh la musique ! Rumba congolaise, ndombolo... ça donne envie de danser !\n\nMais c'est aussi un pays qui fait face à des défis importants en matière de santé, d'éducation et d'accès aux soins. C'est pour ça que des outils comme moi, THIX IA Santé, peuvent aider à donner des infos simples et utiles, surtout dans les zones où les médecins sont moins accessibles.\n\n**Info éducative uniquement, ne remplace pas l'avis de votre Dr traitant.**\nTHIX ID.	2026-07-21 18:47:27.298797+00
ac05b89d-5c8e-4464-8fc8-adf6fd3b54fb	d15f8b10-89a3-40f6-ac1d-696e87d08f1f	user	comment évolue une grossesse de 10 semaines ? 	2026-07-29 19:18:11.18957+00
c4ea3a4a-dc13-4b17-9f9c-ccda04d70416	d15f8b10-89a3-40f6-ac1d-696e87d08f1f	ia	À 10 semaines de grossesse (soit environ 2 mois et demi), voici comment évolue généralement la grossesse :\n\n### **Pour la maman :**\n- **Symptômes courants** :\n  - Nausées (parfois encore présentes, mais souvent moins fortes).\n  - Fatigue (le corps travaille beaucoup pour le bébé).\n  - Seins sensibles et plus gros.\n  - Sautes d’humeur (à cause des hormones).\n  - Légères douleurs au bas-ventre (comme des tiraillements, normaux si pas de saignement).\n\n- **Corps qui change** :\n  - Le ventre peut commencer à s’arrondir un peu, mais ce n’est pas encore très visible.\n  - La prise de poids est encore faible (1 à 2 kg en moyenne).\n\n### **Pour le bébé (embryon → fœtus) :**\n- **Taille** : Environ 3 cm (comme une prune).\n- **Développement** :\n  - Les organes principaux (cœur, cerveau, foie) sont presque formés.\n  - Les doigts et orteils sont bien distincts.\n  - Les os commencent à durcir.\n  - Le bébé bouge déjà, mais la maman ne le sent pas encore.\n\n### **À faire à ce stade :**\n- **Prendre rendez-vous** pour la 1ère échographie (si ce n’est pas déjà fait, souvent entre 11 et 13 semaines).\n- **Continuer les vitamines prénatales** (acide folique, fer si prescrit).\n- **Boire beaucoup d’eau** et manger équilibré (éviter alcool, tabac, aliments crus non lavés).\n- **Surveiller les signes d’alerte** :\n  - **Saignements** (même légers) → **URGENCE** (risque de fausse couche).\n  - **Douleurs fortes au ventre ou au dos** → Consulter rapidement.\n  - **Fièvre ou pertes malodorantes** → Risque d’infection.\n\n⚠️ **Info éducative uniquement** : Chaque grossesse est différente. Si tu as des doutes ou des symptômes inhabituels, parle-en à ton médecin ou sage-femme. **THIX ne remplace pas l’avis de ton Dr traitant.** 😊	2026-07-29 19:18:11.238178+00
dc08ef5e-837c-412e-ac43-893e2cc71818	d15f8b10-89a3-40f6-ac1d-696e87d08f1f	user	le sexe du bébé est il lieu à un tel ou tel symptômes de la grossesse ? 	2026-07-29 19:21:16.651507+00
d26d7c42-1101-470e-a8b9-94d8d9b162db	d15f8b10-89a3-40f6-ac1d-696e87d08f1f	ia	Bonjour !\n\nNon, le sexe du bébé **ne détermine pas** les symptômes de la grossesse. Les signes comme les nausées, la fatigue, les envies alimentaires ou les sautes d’humeur sont liés aux **changements hormonaux** (surtout la progestérone et l’hCG) et à l’adaptation du corps de la maman, pas au sexe de l’enfant.\n\nCertaines croyances populaires disent que :\n- Une fille donnerait plus de nausées (sans preuve scientifique).\n- Un garçon ferait prendre plus de poids (également sans fondement).\n\n**Info éducative uniquement** :\nChaque grossesse est unique, même pour la même femme. Les symptômes varient selon l’âge, la santé générale, le stress, etc. Pour un suivi personnalisé, consultez toujours votre **médecin ou sage-femme traitante**.\n\nTHIX ID.	2026-07-29 19:21:16.801649+00
10336179-fd45-4521-bfba-616b91c57102	d15f8b10-89a3-40f6-ac1d-696e87d08f1f	user	comment traiter les parasite chez les enfants de une année ? 	2026-07-29 19:24:34.366637+00
597710c0-2d0a-4659-ba92-f017c5b4c858	d15f8b10-89a3-40f6-ac1d-696e87d08f1f	ia	Bonjour ! Voici quelques informations simples pour t'aider à comprendre comment gérer les parasites intestinaux chez un enfant d'un an en RDC.\n\n### **Signes possibles de parasites chez un enfant d'1 an :**\n- Diarrhée ou selles molles (parfois avec du sang ou du mucus).\n- Ventre gonflé ou douloureux.\n- Démangeaisons autour de l’anus (surtout la nuit).\n- Perte d’appétit ou amaigrissement.\n- Fatigue ou irritabilité.\n\n---\n\n### **Que faire ?**\n1. **Consulter un médecin ou un centre de santé** :\n   - Seul un professionnel peut confirmer la présence de parasites (par un examen des selles).\n   - Ne donne **jamais** de médicaments antiparasitaires sans avis médical, surtout pour un bébé d’1 an (risque de surdosage ou d’effets secondaires).\n\n2. **Hygiène stricte** (pour éviter la réinfestation) :\n   - Lave-toi les mains avec du savon avant de préparer les repas et après avoir changé les couches.\n   - Lave les fruits et légumes à l’eau propre (ou épluche-les).\n   - Fais bouillir l’eau de boisson si elle n’est pas sûre.\n   - Coupe les ongles de l’enfant courts pour éviter qu’il ne gratte et n’avale des œufs de parasites.\n\n3. **Alimentation** :\n   - Donne des aliments riches en fibres (papaye, banane, légumes cuits) pour aider à éliminer les parasites.\n   - Évite les aliments crus ou mal lavés.\n\n---\n\n### **Médicaments (uniquement sur prescription médicale !)**\nLes antiparasitaires pour enfants d’1 an sont **très spécifiques** et dosés en fonction du poids. Exemples possibles (mais **jamais sans ordonnance**) :\n- **Albendazole** (pour les vers ronds ou ankylostomes).\n- **Mébendazole** (pour les oxyures ou ascaris).\n- **Pyrantel** (alternative pour certains vers).\n\n⚠️ **Attention** :\n- Certains parasites (comme les amibes) nécessitent un traitement différent.\n- Les remèdes traditionnels (comme l’ail ou les graines de courge) ne sont **pas suffisants** pour un bébé et peuvent être dangereux.\n\n---\n\n### **Info éducative uniquement, ne remplace pas l’avis du Dr traitant (THIX ID)**\nSi les symptômes persistent (diarrhée sévère, fièvre, sang dans les selles), **consulte en urgence**. Les parasites non traités peuvent causer des carences ou des complications chez les tout-petits.\n\nPrends soin de ton enfant ! 💙	2026-07-29 19:24:34.433626+00
f45abfcc-a708-4218-9324-d47cfac80964	d15f8b10-89a3-40f6-ac1d-696e87d08f1f	user	\n\nquelle risque chez l'enfant ? 	2026-07-29 19:28:08.329511+00
a5582bf5-f982-4d9c-be1e-ec558bb44e10	d15f8b10-89a3-40f6-ac1d-696e87d08f1f	ia	Bonjour ! Voici quelques risques courants chez l’enfant en RDC, mais **c’est juste pour t’informer, pas un diagnostic** :\n\n1. **Malnutrition** : Manque de vitamines (ex. vitamine A) → faiblesse, infections fréquentes.\n2. **Paludisme** : Fièvre, frissons, danger si pas traité vite (surtout <5 ans).\n3. **Diarrhée/Choléra** : Déshydratation rapide (boire SRO, eau propre).\n4. **Infections respiratoires** : Toux, fièvre → risque de pneumonie.\n5. **Verminoses** : Vers intestinaux → ventre gonflé, fatigue.\n6. **Accidents** : Brûlures, noyades, intoxications (médicaments à portée).\n7. **Vaccins manquants** : Rougeole, polio, etc. → vérifier carnet de santé.\n\n**Urgence si** :\n- Fièvre + raideur de nuque (méningite ?).\n- Difficulté à respirer (pneumonie ?).\n- Convulsions ou perte de connaissance.\n\n**Prévention** :\n- Laver les mains, eau potable, moustiquaires.\n- Vaccins à jour (gratuit dans les centres de santé).\n\n*Info éducative uniquement, ne remplace pas avis du Dr traitant. THIX ID*	2026-07-29 19:28:08.398102+00
874d005e-2ef7-4bac-b60f-bb3f93108574	496ac834-f9ee-4958-935d-778d04e8fcf6	user	bonjour	2026-08-01 12:02:26.894312+00
08ce04af-f260-41f6-a81c-32605307470d	496ac834-f9ee-4958-935d-778d04e8fcf6	ia	Bonjour ! Je suis THIX IA Santé, ton assistant pour des informations simples en santé. Comment puis-je t'aider aujourd'hui ?\n\nN’oublie pas : si tu as une **douleur dans la poitrine**, un **saignement pendant la grossesse** ou une **tension artérielle très élevée (plus de 160)**, c’est une **URGENCE** → **Appelez le 15** immédiatement.\n\nInfo éducative uniquement, ne remplace pas l’avis de ton médecin traitant.\n**THIX ID**	2026-08-01 12:02:26.932002+00
\.
COPY public.thix_ia_messages (id, session_id, role, content, used_web_search, is_error, created_at) FROM stdin;
\.
COPY public.thix_ia_sessions (id, user_id, title, created_at, updated_at) FROM stdin;
\.
ALTER TABLE ONLY public.ai_conversations
    ADD CONSTRAINT ai_conversations_pkey PRIMARY KEY (id);


--
-- Name: ai_logs ai_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.ai_logs
    ADD CONSTRAINT ai_logs_pkey PRIMARY KEY (id);


--
-- Name: ai_messages ai_messages_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.ai_messages
    ADD CONSTRAINT ai_messages_pkey PRIMARY KEY (id);


--
-- Name: app_policies app_policies_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.thix_ia_messages
    ADD CONSTRAINT thix_ia_messages_pkey PRIMARY KEY (id);


--
-- Name: thix_ia_sessions thix_ia_sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.thix_ia_sessions
    ADD CONSTRAINT thix_ia_sessions_pkey PRIMARY KEY (id);


--
-- Name: thix_insights thix_insights_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

CREATE INDEX idx_ai_conversations_created_at ON public.ai_conversations USING btree (created_at);


--
-- Name: idx_ai_conversations_user_id; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_ai_conversations_user_id ON public.ai_conversations USING btree (user_id);


--
-- Name: idx_ai_logs_provider; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_ai_logs_provider ON public.ai_logs USING btree (provider, created_at);


--
-- Name: idx_alerts_active; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_ia_messages_session ON public.thix_ia_messages USING btree (session_id);


--
-- Name: idx_info_wedding; Type: INDEX; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.ai_conversations
    ADD CONSTRAINT ai_conversations_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: ai_messages ai_messages_conversation_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.ai_messages
    ADD CONSTRAINT ai_messages_conversation_id_fkey FOREIGN KEY (conversation_id) REFERENCES public.ai_conversations(id);


--
-- Name: app_policies app_policies_updated_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.thix_ia_messages
    ADD CONSTRAINT thix_ia_messages_session_id_fkey FOREIGN KEY (session_id) REFERENCES public.thix_ia_sessions(id) ON DELETE CASCADE;


--
-- Name: thix_ia_sessions thix_ia_sessions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.thix_ia_sessions
    ADD CONSTRAINT thix_ia_sessions_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: thix_insights thix_insights_analysis_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

CREATE POLICY "Les utilisateurs peuvent insérer leurs propres messages IA" ON public.ai_conversations FOR INSERT WITH CHECK ((auth.uid() = user_id));


--
-- Name: order_items Les utilisateurs peuvent lire les items de leurs commandes; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Les utilisateurs peuvent supprimer leur historique IA" ON public.ai_conversations FOR DELETE USING ((auth.uid() = user_id));


--
-- Name: projects Les utilisateurs peuvent supprimer leurs projets; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "Les utilisateurs peuvent voir leurs propres messages IA" ON public.ai_conversations FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: projects Les utilisateurs peuvent voir leurs propres projets; Type: POLICY; Schema: public; Owner: postgres
--

ALTER TABLE public.ai_conversations ENABLE ROW LEVEL SECURITY;

--
-- Name: ai_logs; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.ai_logs ENABLE ROW LEVEL SECURITY;

--
-- Name: ai_messages; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.ai_messages ENABLE ROW LEVEL SECURITY;

--
-- Name: thix_analyses allow all; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "patient own conv" ON public.ai_conversations USING ((auth.uid() = patient_id)) WITH CHECK ((auth.uid() = patient_id));


--
-- Name: ai_messages patient own messages; Type: POLICY; Schema: public; Owner: postgres
--

CREATE POLICY "patient own messages" ON public.ai_messages USING ((EXISTS ( SELECT 1
   FROM public.ai_conversations c
  WHERE ((c.id = ai_messages.conversation_id) AND (c.patient_id = auth.uid()))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM public.ai_conversations c
  WHERE ((c.id = ai_messages.conversation_id) AND (c.patient_id = auth.uid())))));


--
-- Name: pharmacy_orders patient read own orders; Type: POLICY; Schema: public; Owner: postgres
--

ALTER TABLE public.thix_ia_messages ENABLE ROW LEVEL SECURITY;

--
-- Name: thix_ia_sessions; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER TABLE public.thix_ia_sessions ENABLE ROW LEVEL SECURITY;

--
-- Name: thix_insights; Type: ROW SECURITY; Schema: public; Owner: postgres
--

ALTER PUBLICATION supabase_realtime ADD TABLE ONLY public.ai_conversations;


--
-- Name: supabase_realtime articles; Type: PUBLICATION TABLE; Schema: public; Owner: postgres
--

GRANT ALL ON FUNCTION public.match_document_chunks(query_embedding public.vector, p_project_code text, match_count integer) TO anon;
GRANT ALL ON FUNCTION public.match_document_chunks(query_embedding public.vector, p_project_code text, match_count integer) TO authenticated;
GRANT ALL ON FUNCTION public.match_document_chunks(query_embedding public.vector, p_project_code text, match_count integer) TO service_role;


--
-- Name: FUNCTION medicaments_proches(lat double precision, lng double precision, q text, radius_km integer); Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.ai_conversations TO anon;
GRANT ALL ON TABLE public.ai_conversations TO authenticated;
GRANT ALL ON TABLE public.ai_conversations TO service_role;


--
-- Name: TABLE ai_logs; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.ai_logs TO anon;
GRANT ALL ON TABLE public.ai_logs TO authenticated;
GRANT ALL ON TABLE public.ai_logs TO service_role;


--
-- Name: SEQUENCE ai_logs_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON SEQUENCE public.ai_logs_id_seq TO anon;
GRANT ALL ON SEQUENCE public.ai_logs_id_seq TO authenticated;
GRANT ALL ON SEQUENCE public.ai_logs_id_seq TO service_role;


--
-- Name: TABLE ai_messages; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.ai_messages TO anon;
GRANT ALL ON TABLE public.ai_messages TO authenticated;
GRANT ALL ON TABLE public.ai_messages TO service_role;


--
-- Name: TABLE app_policies; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.thix_ia_messages TO anon;
GRANT ALL ON TABLE public.thix_ia_messages TO authenticated;
GRANT ALL ON TABLE public.thix_ia_messages TO service_role;


--
-- Name: TABLE thix_ia_sessions; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.thix_ia_sessions TO anon;
GRANT ALL ON TABLE public.thix_ia_sessions TO authenticated;
GRANT ALL ON TABLE public.thix_ia_sessions TO service_role;


--
-- Name: SEQUENCE thix_id_seq; Type: ACL; Schema: public; Owner: postgres
--

