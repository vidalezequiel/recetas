'use client';
/* eslint-disable @next/next/no-img-element -- local data URLs are previewed before a media backend exists */

import { ChangeEvent, FormEvent, useEffect, useMemo, useRef, useState } from 'react';

type Recipe = {
  id: string;
  name: string;
  description: string;
  category: string;
  time: number;
  difficulty: 'Muy fácil' | 'Fácil' | 'Intermedia' | 'Avanzada';
  servings: number;
  status: 'Publicada' | 'Borrador';
  image: string;
  gallery?: string[];
  ingredients: string[];
  steps: string[];
  updatedAt: string;
  source?: 'admin' | 'user';
  author?: string;
};

type FormState = Omit<Recipe, 'id' | 'ingredients' | 'steps' | 'updatedAt'> & {
  ingredientsText: string;
  stepsText: string;
};

const storageKey = 'recetas-admin-catalog-v1';
const apiBase = 'http://127.0.0.1:8000/api';
const emptyForm: FormState = {
  name: '', description: '', category: 'Cena', time: 30, difficulty: 'Fácil',
  servings: 2, status: 'Borrador', image: '', ingredientsText: '', stepsText: '',
};

const seedRecipes: Recipe[] = [
  {
    id: 'pollo-arroz', name: 'Pollo dorado con arroz cremoso',
    description: 'Reconfortante, simple y listo en una sola sartén.', category: 'Cena',
    time: 30, difficulty: 'Fácil', servings: 2, status: 'Publicada', image: '',
    ingredients: ['350 g | Pechuga de pollo', '160 g | Arroz', '1 u | Cebolla', '450 ml | Caldo', '100 ml | Crema'],
    steps: ['Cortar y condimentar el pollo.', 'Dorar el pollo y reservar.', 'Rehogar cebolla y agregar el arroz.', 'Sumar caldo y cocinar.', 'Terminar con crema y queso.'],
    updatedAt: '2026-08-27T18:00:00.000Z',
  },
  {
    id: 'pasta-despensa', name: 'Pasta rápida de la despensa',
    description: 'Cremosa, intensa y con muy pocas cosas.', category: 'Pastas',
    time: 20, difficulty: 'Muy fácil', servings: 2, status: 'Publicada', image: '',
    ingredients: ['200 g | Pasta seca', '2 u | Tomates', '2 dientes | Ajo', '100 g | Queso crema'],
    steps: ['Hervir la pasta.', 'Dorar el ajo y sumar tomates.', 'Agregar queso crema.', 'Mezclar y servir.'],
    updatedAt: '2026-08-27T17:00:00.000Z',
  },
  {
    id: 'salteado-verduras', name: 'Salteado fresco de verduras',
    description: 'Liviano, crocante y adaptable a lo que haya.', category: 'Saludable',
    time: 25, difficulty: 'Fácil', servings: 2, status: 'Borrador', image: '',
    ingredients: ['1 u | Brócoli', '1 u | Zanahoria', '1 u | Morrón', '2 cdas | Salsa de soja'],
    steps: ['Cortar las verduras.', 'Calentar el wok.', 'Saltear por tandas.', 'Condimentar y servir.'],
    updatedAt: '2026-08-27T16:00:00.000Z',
  },
];

const categories = ['Desayuno', 'Almuerzo', 'Cena', 'Pastas', 'Saludable', 'Vegetariano', 'Postres'];

type ApiRecipe = {
  id: number; title: string; description: string | null; category: string;
  prep_minutes: number; cook_minutes: number; difficulty: Recipe['difficulty'];
  servings: number; status: 'draft' | 'published'; image_url: string | null;
  images?: Array<{ id: string; url: string; is_primary: boolean }>;
  ingredients: Array<{ name: string; quantity: string | number | null; unit: string | null }>;
  steps: Array<{ instruction: string }>;
  updated_at: string;
  source: 'admin' | 'user';
  author_name: string | null;
};

function fromApi(recipe: ApiRecipe): Recipe {
  return {
    id: String(recipe.id), name: recipe.title, description: recipe.description ?? '',
    category: recipe.category, time: recipe.prep_minutes + recipe.cook_minutes,
    difficulty: recipe.difficulty, servings: recipe.servings,
    status: recipe.status === 'published' ? 'Publicada' : 'Borrador',
    image: recipe.image_url ?? '', gallery: recipe.images?.map((image) => image.url) ?? [],
    ingredients: recipe.ingredients.map((item) => {
      const quantity = item.quantity == null ? '' : String(Number(item.quantity)).replace('.', ',');
      return `${quantity}${item.unit ? ` ${item.unit}` : ''} | ${item.name}`.trim();
    }),
    steps: recipe.steps.map((step) => step.instruction), updatedAt: recipe.updated_at,
    source: recipe.source, author: recipe.author_name ?? undefined,
  };
}

function ingredientPayload(line: string) {
  const [amountPart = '', namePart = line] = line.includes('|') ? line.split('|', 2) : ['', line];
  const match = amountPart.trim().match(/^([\d.,]+)\s*(.*)$/);
  return {
    name: namePart.trim(),
    quantity: match ? Number(match[1].replace(',', '.')) : null,
    unit: match?.[2]?.trim() || null,
  };
}

type IngredientEditorRow = { quantity: string; unit: string; name: string };

function ingredientEditorRows(text: string): IngredientEditorRow[] {
  const lines = text ? text.split('\n') : [''];
  return lines.map((line) => {
    const payload = ingredientPayload(line);
    return {
      quantity: payload.quantity == null ? '' : String(payload.quantity).replace('.', ','),
      unit: payload.unit ?? '',
      name: payload.name === line && !line.includes('|') ? line : payload.name,
    };
  });
}

function serializeIngredientRows(rows: IngredientEditorRow[]): string {
  return rows.map((row) => `${row.quantity} ${row.unit} | ${row.name}`.trim()).join('\n');
}

async function fetchAllApiRecipes(): Promise<ApiRecipe[]> {
  const collected: ApiRecipe[] = [];
  let page = 1;
  let lastPage = 1;

  do {
    const response = await fetch(`${apiBase}/recipes?per_page=100&page=${page}`);
    if (!response.ok) throw new Error('API unavailable');
    const payload = await response.json() as {
      data: ApiRecipe[];
      meta?: { current_page?: number; last_page?: number };
    };
    collected.push(...payload.data);
    lastPage = payload.meta?.last_page ?? 1;
    page += 1;
  } while (page <= lastPage);

  return collected;
}

export default function Home() {
  const [view, setView] = useState<'panel' | 'recetas' | 'ingredientes' | 'configuracion'>('panel');
  const [recipes, setRecipes] = useState<Recipe[]>(seedRecipes);
  const [ready, setReady] = useState(false);
  const [apiOnline, setApiOnline] = useState(false);
  const [query, setQuery] = useState('');
  const [statusFilter, setStatusFilter] = useState('Todas');
  const [editorOpen, setEditorOpen] = useState(false);
  const [editingId, setEditingId] = useState<string | null>(null);
  const [form, setForm] = useState<FormState>(emptyForm);
  const [toast, setToast] = useState('');
  const [selectedIds, setSelectedIds] = useState<Set<string>>(new Set());
  const [bulkBusy, setBulkBusy] = useState(false);
  const importRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    const timer = window.setTimeout(async () => {
      try {
        const catalog = await fetchAllApiRecipes();
        setRecipes(catalog.map(fromApi)); setApiOnline(true);
      } catch {
        const saved = window.localStorage.getItem(storageKey);
        if (saved) {
          try { setRecipes(JSON.parse(saved) as Recipe[]); } catch { setRecipes(seedRecipes); }
        }
        setApiOnline(false);
      }
      setReady(true);
    }, 0);
    return () => window.clearTimeout(timer);
  }, []);

  useEffect(() => {
    if (ready) window.localStorage.setItem(storageKey, JSON.stringify(recipes));
  }, [recipes, ready]);

  useEffect(() => {
    if (!toast) return;
    const timer = window.setTimeout(() => setToast(''), 2600);
    return () => window.clearTimeout(timer);
  }, [toast]);

  const filtered = useMemo(() => recipes.filter((recipe) => {
    const matchesText = `${recipe.name} ${recipe.category}`.toLowerCase().includes(query.toLowerCase());
    return matchesText && (statusFilter === 'Todas' || recipe.status === statusFilter);
  }), [recipes, query, statusFilter]);

  const uniqueIngredients = useMemo(() => {
    const names = recipes.flatMap((recipe) => recipe.ingredients.map((item) => item.split('|').at(-1)?.trim() || item));
    return [...new Set(names)].sort((a, b) => a.localeCompare(b));
  }, [recipes]);

  function openNewRecipe() {
    setEditingId(null); setForm(emptyForm); setEditorOpen(true);
  }

  function openEdit(recipe: Recipe) {
    setEditingId(recipe.id);
    setForm({
      name: recipe.name, description: recipe.description, category: recipe.category,
      time: recipe.time, difficulty: recipe.difficulty, servings: recipe.servings,
      status: recipe.status, image: recipe.image, gallery: recipe.gallery,
      ingredientsText: recipe.ingredients.join('\n'), stepsText: recipe.steps.join('\n'),
      source: recipe.source, author: recipe.author,
    });
    setEditorOpen(true);
  }

  function updateIngredient(index: number, field: keyof IngredientEditorRow, value: string) {
    const rows = ingredientEditorRows(form.ingredientsText);
    rows[index] = { ...rows[index], [field]: value };
    setForm({ ...form, ingredientsText: serializeIngredientRows(rows) });
  }

  function addIngredient() {
    const rows = ingredientEditorRows(form.ingredientsText);
    rows.push({ quantity: '', unit: '', name: '' });
    setForm({ ...form, ingredientsText: serializeIngredientRows(rows) });
  }

  function removeIngredient(index: number) {
    const rows = ingredientEditorRows(form.ingredientsText).filter((_, rowIndex) => rowIndex !== index);
    setForm({ ...form, ingredientsText: serializeIngredientRows(rows.length ? rows : [{ quantity: '', unit: '', name: '' }]) });
  }

  function updateStep(index: number, value: string) {
    const steps = form.stepsText ? form.stepsText.split('\n') : [''];
    steps[index] = value.replace(/\n/g, ' ');
    setForm({ ...form, stepsText: steps.join('\n') });
  }

  function addStep() {
    const steps = form.stepsText ? form.stepsText.split('\n') : [''];
    setForm({ ...form, stepsText: [...steps, ''].join('\n') });
  }

  function removeStep(index: number) {
    const steps = (form.stepsText ? form.stepsText.split('\n') : ['']).filter((_, stepIndex) => stepIndex !== index);
    setForm({ ...form, stepsText: (steps.length ? steps : ['']).join('\n') });
  }

  async function saveRecipe(event: FormEvent) {
    event.preventDefault();
    const ingredients = form.ingredientsText.split('\n').map((line) => line.trim()).filter(Boolean);
    const steps = form.stepsText.split('\n').map((line) => line.trim()).filter(Boolean);
    if (!form.name.trim() || ingredients.length === 0 || steps.length === 0) {
      setToast('Completá el nombre, los ingredientes y los pasos.'); return;
    }
    const record: Recipe = {
      id: editingId ?? `${Date.now()}-${form.name.toLowerCase().replace(/[^a-z0-9]+/g, '-')}`,
      name: form.name.trim(), description: form.description.trim(), category: form.category,
      time: Number(form.time), difficulty: form.difficulty, servings: Number(form.servings),
      status: form.status, image: form.image, ingredients, steps, updatedAt: new Date().toISOString(),
      source: form.source, author: form.author,
    };
    const prepMinutes = Math.min(10, Number(form.time));
    const apiPayload = {
      title: form.name.trim(), description: form.description.trim() || null,
      category: form.category, prep_minutes: prepMinutes,
      cook_minutes: Math.max(0, Number(form.time) - prepMinutes),
      difficulty: form.difficulty, servings: Number(form.servings),
      status: form.status === 'Publicada' ? 'published' : 'draft',
      source: form.source ?? 'admin', author_name: form.author ?? null,
      image_url: form.image.startsWith('data:') ? null : (form.image || null),
      ingredients: ingredients.map(ingredientPayload),
      steps: steps.map((instruction) => ({ instruction })),
    };
    try {
      const response = await fetch(`${apiBase}/recipes${editingId ? `/${editingId}` : ''}`, {
        method: editingId ? 'PUT' : 'POST', headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
        body: JSON.stringify(apiPayload),
      });
      if (!response.ok) throw new Error('No se pudo guardar');
      const payload = await response.json() as { data: ApiRecipe };
      const saved = fromApi(payload.data);
      setRecipes((current) => editingId ? current.map((item) => item.id === editingId ? saved : item) : [saved, ...current]);
      setApiOnline(true); setEditorOpen(false); setToast(editingId ? 'Receta actualizada en la API.' : 'Receta guardada en la API.');
    } catch {
      setRecipes((current) => editingId ? current.map((item) => item.id === editingId ? record : item) : [record, ...current]);
      setApiOnline(false); setEditorOpen(false); setToast('API desconectada: guardamos una copia local.');
    }
  }

  async function removeRecipe(recipe: Recipe) {
    if (!window.confirm(`¿Eliminar "${recipe.name}"?`)) return;
    if (apiOnline && !recipe.id.includes('-')) {
      try {
        const response = await fetch(`${apiBase}/recipes/${recipe.id}`, { method: 'DELETE', headers: { Accept: 'application/json' } });
        if (!response.ok) throw new Error('No se pudo eliminar');
      } catch { setToast('No pudimos eliminarla de la API.'); return; }
    }
    setRecipes((current) => current.filter((item) => item.id !== recipe.id));
    setSelectedIds((current) => { const next = new Set(current); next.delete(recipe.id); return next; });
    setToast('Receta eliminada.');
  }

  function toggleRecipe(recipeId: string) {
    setSelectedIds((current) => {
      const next = new Set(current);
      if (next.has(recipeId)) next.delete(recipeId); else next.add(recipeId);
      return next;
    });
  }

  function toggleAllRecipes(ids: string[]) {
    setSelectedIds((current) => {
      const next = new Set(current);
      const allSelected = ids.length > 0 && ids.every((id) => next.has(id));
      ids.forEach((id) => allSelected ? next.delete(id) : next.add(id));
      return next;
    });
  }

  async function bulkUpdateStatus(status: Recipe['status']) {
    const ids = [...selectedIds];
    if (ids.length === 0) return;
    if (!apiOnline) { setToast('La API debe estar conectada para actualizar varias recetas.'); return; }
    setBulkBusy(true);
    try {
      const response = await fetch(`${apiBase}/recipes/bulk-status`, {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
        body: JSON.stringify({ ids: ids.map(Number), status: status === 'Publicada' ? 'published' : 'draft' }),
      });
      if (!response.ok) throw new Error('Bulk update failed');
      setRecipes((current) => current.map((recipe) => selectedIds.has(recipe.id) ? { ...recipe, status, updatedAt: new Date().toISOString() } : recipe));
      setSelectedIds(new Set());
      setToast(`${ids.length} recetas pasaron a ${status.toLowerCase()}.`);
    } catch {
      setToast('No pudimos actualizar las recetas seleccionadas.');
    } finally {
      setBulkBusy(false);
    }
  }

  function exportCatalog() {
    const blob = new Blob([JSON.stringify(recipes, null, 2)], { type: 'application/json' });
    const url = URL.createObjectURL(blob); const link = document.createElement('a');
    link.href = url; link.download = `recetas-respaldo-${new Date().toISOString().slice(0, 10)}.json`;
    link.click(); URL.revokeObjectURL(url); setToast('Respaldo exportado.');
  }

  async function importCatalog(event: ChangeEvent<HTMLInputElement>) {
    const file = event.target.files?.[0]; if (!file) return;
    try {
      const data = JSON.parse(await file.text()) as Recipe[];
      if (!Array.isArray(data)) throw new Error('Formato inválido');
      setRecipes(data); setToast('Catálogo importado correctamente.');
    } catch { setToast('No pudimos importar ese archivo.'); }
    event.target.value = '';
  }

  async function loadImage(event: ChangeEvent<HTMLInputElement>) {
    const file = event.target.files?.[0]; if (!file) return;
    if (file.size > 1_500_000) { setToast('La imagen debe pesar menos de 1,5 MB en modo local.'); return; }
    const reader = new FileReader();
    reader.onload = () => setForm((current) => ({ ...current, image: String(reader.result) }));
    reader.readAsDataURL(file);
  }

  const published = recipes.filter((recipe) => recipe.status === 'Publicada').length;
  const drafts = recipes.length - published;

  return (
    <main className="min-h-screen bg-[#f5f3ed] text-[#181814]">
      <aside className="fixed inset-y-0 left-0 z-30 hidden w-64 flex-col bg-[#181814] p-6 text-white lg:flex">
        <button onClick={() => setView('panel')} className="flex items-center gap-3 text-lg font-bold">
          <span className="grid h-10 w-10 place-items-center rounded-full bg-[#dfff64] text-[#181814]">✶</span> Recetas
        </button>
        <p className="mt-2 text-xs uppercase tracking-[0.2em] text-white/45">Centro de contenido</p>
        <nav className="mt-12 space-y-2 text-sm font-semibold">
          {[
            ['panel', '▦', 'Panel'], ['recetas', '≡', 'Recetas'],
            ['ingredientes', '○', 'Ingredientes'], ['configuracion', '⚙', 'Configuración'],
          ].map(([id, icon, label]) => (
            <button key={id} onClick={() => setView(id as typeof view)} className={`flex w-full items-center gap-3 rounded-xl px-4 py-3 text-left transition ${view === id ? 'bg-white/12 text-white' : 'text-white/60 hover:bg-white/5 hover:text-white'}`}>
              <span>{icon}</span>{label}
            </button>
          ))}
        </nav>
        <div className="mt-auto rounded-2xl bg-white/8 p-4 text-sm text-white/60">{apiOnline ? 'API conectada' : 'Modo local de respaldo'}<br/><strong className={apiOnline ? 'text-[#dfff64]' : 'text-[#ffc97a]'}>{apiOnline ? 'Laravel · Sincronización activa' : 'Esperando localhost:8000'}</strong></div>
      </aside>

      <section className="px-5 pb-24 pt-6 lg:ml-64 lg:px-10 lg:py-9">
        <header className="flex items-center justify-between gap-4">
          <div>
            <p className="text-xs font-bold uppercase tracking-[0.16em] text-[#77756c]">Catálogo local</p>
            <h1 className="mt-2 text-3xl font-bold tracking-[-0.04em] sm:text-4xl">
              {view === 'panel' ? 'Centro de recetas' : view === 'recetas' ? 'Todas las recetas' : view === 'ingredientes' ? 'Ingredientes' : 'Configuración'}
            </h1>
          </div>
          <button onClick={openNewRecipe} className="rounded-2xl bg-[#181814] px-5 py-3 text-sm font-bold text-white shadow-lg shadow-black/10">+ Nueva receta</button>
        </header>

        <nav className="mt-6 flex gap-2 overflow-x-auto lg:hidden">
          {['panel', 'recetas', 'ingredientes', 'configuracion'].map((id) => (
            <button key={id} onClick={() => setView(id as typeof view)} className={`whitespace-nowrap rounded-full px-4 py-2 text-sm font-bold ${view === id ? 'bg-[#181814] text-white' : 'bg-white'}`}>{id === 'panel' ? 'Panel' : id[0].toUpperCase() + id.slice(1)}</button>
          ))}
        </nav>

        {view === 'panel' && (
          <>
            <div className="mt-9 grid gap-4 sm:grid-cols-3">
              {[
                ['Recetas', String(recipes.length), `${published} publicadas`],
                ['Ingredientes', String(uniqueIngredients.length), `${categories.length} categorías`],
                ['Borradores', String(drafts), drafts ? 'Listos para revisar' : 'Todo publicado'],
              ].map(([label, value, note], index) => (
                <article key={label} className={`rounded-3xl p-6 ${index === 0 ? 'bg-[#dfff64]' : 'bg-white'}`}>
                  <p className="text-xs font-bold uppercase tracking-[0.12em] text-black/55">{label}</p>
                  <p className="mt-5 text-4xl font-bold tracking-tight">{value}</p><p className="mt-2 text-sm text-black/55">{note}</p>
                </article>
              ))}
            </div>
            <RecipeTable recipes={recipes.slice(0, 5)} onEdit={openEdit} onRemove={removeRecipe} onShowAll={() => setView('recetas')} title="Recetas recientes" />
          </>
        )}

        {view === 'recetas' && (
          <>
            <div className="mt-8 flex flex-col gap-3 sm:flex-row">
              <label className="relative flex-1"><span className="sr-only">Buscar recetas</span><input value={query} onChange={(event) => setQuery(event.target.value)} placeholder="Buscar por nombre o categoría..." className="w-full rounded-2xl border border-[#dedbd1] bg-white px-5 py-3.5 outline-none focus:border-[#181814]" /></label>
              <select value={statusFilter} onChange={(event) => setStatusFilter(event.target.value)} className="rounded-2xl border border-[#dedbd1] bg-white px-5 py-3.5 font-semibold">
                <option>Todas</option><option>Publicada</option><option>Borrador</option>
              </select>
            </div>
            {filtered.length ? <RecipeTable recipes={filtered} onEdit={openEdit} onRemove={removeRecipe} title={`${filtered.length} recetas`} selectedIds={selectedIds} onToggle={toggleRecipe} onToggleAll={toggleAllRecipes} onBulkStatus={bulkUpdateStatus} bulkBusy={bulkBusy} /> : <EmptyPanel title="No hay coincidencias" text="Probá otra búsqueda o creá una receta nueva." />}
          </>
        )}

        {view === 'ingredientes' && (
          <section className="mt-8 rounded-3xl bg-white p-6 sm:p-8">
            <div className="flex items-end justify-between gap-4"><div><p className="text-xs font-bold uppercase tracking-[0.13em] text-[#77756c]">Base normalizada</p><h2 className="mt-1 text-2xl font-bold">{uniqueIngredients.length} ingredientes</h2></div><span className="rounded-full bg-[#eaf2dc] px-3 py-1 text-xs font-bold text-[#46652f]">Generados desde recetas</span></div>
            <div className="mt-6 grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
              {uniqueIngredients.map((ingredient) => <div key={ingredient} className="flex items-center gap-3 rounded-2xl border border-[#e8e5dc] p-4"><span className="grid h-9 w-9 place-items-center rounded-full bg-[#f0eee7]">○</span><strong className="text-sm">{ingredient}</strong></div>)}
            </div>
          </section>
        )}

        {view === 'configuracion' && (
          <section className="mt-8 grid gap-5 lg:grid-cols-2">
            <article className="rounded-3xl bg-white p-7"><p className="text-xs font-bold uppercase tracking-[0.13em] text-[#77756c]">Respaldo</p><h2 className="mt-2 text-2xl font-bold">Tus datos locales</h2><p className="mt-3 text-sm leading-6 text-[#6f6d65]">Exportá el catálogo antes de limpiar el navegador o cambiar de computadora. Luego podrás importarlo aquí o migrarlo al backend.</p><div className="mt-6 flex flex-wrap gap-3"><button onClick={exportCatalog} className="rounded-xl bg-[#181814] px-4 py-3 text-sm font-bold text-white">Exportar JSON</button><button onClick={() => importRef.current?.click()} className="rounded-xl border border-[#d7d4ca] px-4 py-3 text-sm font-bold">Importar respaldo</button><input ref={importRef} onChange={importCatalog} type="file" accept="application/json" className="hidden" /></div></article>
            <article className="rounded-3xl bg-white p-7"><p className="text-xs font-bold uppercase tracking-[0.13em] text-[#77756c]">Estado</p><h2 className="mt-2 text-2xl font-bold">{apiOnline ? 'API Laravel conectada' : 'Respaldo local activo'}</h2><ul className="mt-5 space-y-3 text-sm"><li className="flex gap-3"><span className="text-[#527d39]">●</span> {apiOnline ? 'Altas, ediciones y borrados en SQLite' : 'Datos protegidos en este navegador'}</li><li className="flex gap-3"><span className="text-[#527d39]">●</span> Exportación JSON disponible</li><li className="flex gap-3"><span className="text-[#527d39]">●</span> Galerías servidas desde el almacenamiento local</li></ul></article>
          </section>
        )}
      </section>

      {editorOpen && (
        <div className="fixed inset-0 z-50 overflow-y-auto bg-black/55 p-3 backdrop-blur-sm sm:p-6" role="dialog" aria-modal="true" aria-label="Editor de receta">
          <form onSubmit={saveRecipe} className="mx-auto my-3 max-w-4xl overflow-hidden rounded-[28px] bg-[#f7f5ef] shadow-2xl sm:my-8">
            <header className="sticky top-0 z-10 flex items-center justify-between border-b border-[#e4e1d8] bg-[#f7f5ef]/95 px-5 py-4 backdrop-blur sm:px-8"><div><p className="text-xs font-bold uppercase tracking-[0.13em] text-[#77756c]">{editingId ? 'Editar receta' : 'Nueva receta'}</p><h2 className="mt-1 text-2xl font-bold">{form.name || 'Receta sin nombre'}</h2></div><button type="button" onClick={() => setEditorOpen(false)} aria-label="Cerrar editor" className="grid h-11 w-11 place-items-center rounded-full bg-white text-xl">×</button></header>
            <div className="grid gap-7 p-5 sm:p-8 lg:grid-cols-[1fr_300px]">
              <div className="space-y-5">
                <Field label="Nombre de la receta"><input required value={form.name} onChange={(event) => setForm({ ...form, name: event.target.value })} className="input" placeholder="Ej: Pollo dorado con arroz" /></Field>
                <Field label="Descripción"><textarea value={form.description} onChange={(event) => setForm({ ...form, description: event.target.value })} className="input min-h-24 resize-y" placeholder="Una frase breve y tentadora" /></Field>
                <section>
                  <div className="flex items-center justify-between"><div><h3 className="font-bold">Ingredientes</h3><p className="mt-1 text-xs text-[#77756c]">Completá cada dato por separado.</p></div><button type="button" onClick={addIngredient} className="rounded-xl bg-white px-3 py-2 text-sm font-bold">+ Agregar</button></div>
                  <div className="mt-3 space-y-2">
                    {ingredientEditorRows(form.ingredientsText).map((row, index) => (
                      <div key={index} className="grid grid-cols-[72px_90px_1fr_38px] gap-2 rounded-2xl bg-white p-2">
                        <input aria-label={`Cantidad ingrediente ${index + 1}`} value={row.quantity} onChange={(event) => updateIngredient(index, 'quantity', event.target.value)} className="input px-2" placeholder="350" />
                        <input aria-label={`Unidad ingrediente ${index + 1}`} value={row.unit} onChange={(event) => updateIngredient(index, 'unit', event.target.value)} className="input px-2" placeholder="g" />
                        <input aria-label={`Nombre ingrediente ${index + 1}`} required value={row.name} onChange={(event) => updateIngredient(index, 'name', event.target.value)} className="input" placeholder="Pechuga de pollo" />
                        <button type="button" onClick={() => removeIngredient(index)} aria-label={`Eliminar ingrediente ${index + 1}`} className="rounded-xl text-xl text-[#a13e35] hover:bg-[#fff0ed]">×</button>
                      </div>
                    ))}
                  </div>
                </section>
                <section>
                  <div className="flex items-center justify-between"><div><h3 className="font-bold">Preparación</h3><p className="mt-1 text-xs text-[#77756c]">Un paso claro por tarjeta.</p></div><button type="button" onClick={addStep} className="rounded-xl bg-white px-3 py-2 text-sm font-bold">+ Agregar paso</button></div>
                  <div className="mt-3 space-y-3">
                    {(form.stepsText ? form.stepsText.split('\n') : ['']).map((step, index) => (
                      <div key={index} className="grid grid-cols-[38px_1fr_38px] items-start gap-2 rounded-2xl bg-white p-3">
                        <span className="grid h-9 w-9 place-items-center rounded-full bg-[#dfff64] text-sm font-black">{index + 1}</span>
                        <textarea aria-label={`Paso ${index + 1}`} required value={step} onChange={(event) => updateStep(index, event.target.value)} className="input min-h-20 resize-y" placeholder="Explicá qué hay que hacer en este paso" />
                        <button type="button" onClick={() => removeStep(index)} aria-label={`Eliminar paso ${index + 1}`} className="grid h-9 w-9 place-items-center rounded-xl text-xl text-[#a13e35] hover:bg-[#fff0ed]">×</button>
                      </div>
                    ))}
                  </div>
                </section>
              </div>
              <aside className="space-y-5">
                <Field label="Foto principal">
                  <label className="grid min-h-44 cursor-pointer place-items-center overflow-hidden rounded-2xl border-2 border-dashed border-[#d8d5cb] bg-white text-center">
                    {form.image ? <img src={form.image} alt="Vista previa" className="h-48 w-full object-cover" /> : <span className="px-5 text-sm text-[#77756c]"><b className="block text-2xl text-[#181814]">+</b>Elegir una imagen<br/><small>Hasta 1,5 MB en modo local</small></span>}
                    <input type="file" accept="image/*" onChange={loadImage} className="hidden" />
                  </label>
                </Field>
                {form.gallery && form.gallery.length > 1 && (
                  <div><p className="mb-2 text-sm font-bold">Galería · {form.gallery.length} fotos</p><div className="grid max-h-44 grid-cols-4 gap-2 overflow-y-auto">{form.gallery.map((image, index) => <img key={image} src={image} alt={`Foto ${index + 1}`} className="aspect-square w-full rounded-xl object-cover" />)}</div></div>
                )}
                <div className="grid grid-cols-2 gap-3">
                  <Field label="Categoría"><select value={form.category} onChange={(event) => setForm({ ...form, category: event.target.value })} className="input">{categories.map((category) => <option key={category}>{category}</option>)}</select></Field>
                  <Field label="Tiempo"><input type="number" min="1" value={form.time} onChange={(event) => setForm({ ...form, time: Number(event.target.value) })} className="input" /></Field>
                  <Field label="Porciones"><input type="number" min="1" value={form.servings} onChange={(event) => setForm({ ...form, servings: Number(event.target.value) })} className="input" /></Field>
                  <Field label="Dificultad"><select value={form.difficulty} onChange={(event) => setForm({ ...form, difficulty: event.target.value as Recipe['difficulty'] })} className="input"><option>Muy fácil</option><option>Fácil</option><option>Intermedia</option><option>Avanzada</option></select></Field>
                </div>
                <Field label="Estado"><select value={form.status} onChange={(event) => setForm({ ...form, status: event.target.value as Recipe['status'] })} className="input"><option>Borrador</option><option>Publicada</option></select></Field>
              </aside>
            </div>
            <footer className="flex justify-end gap-3 border-t border-[#e4e1d8] bg-white px-5 py-4 sm:px-8"><button type="button" onClick={() => setEditorOpen(false)} className="rounded-xl px-5 py-3 text-sm font-bold">Cancelar</button><button type="submit" className="rounded-xl bg-[#181814] px-6 py-3 text-sm font-bold text-white">Guardar receta</button></footer>
          </form>
        </div>
      )}

      {toast && <div role="status" className="fixed bottom-6 left-1/2 z-[70] -translate-x-1/2 rounded-2xl bg-[#181814] px-5 py-3 text-sm font-semibold text-white shadow-xl">{toast}</div>}
    </main>
  );
}

function RecipeTable({ recipes, onEdit, onRemove, onShowAll, title, selectedIds, onToggle, onToggleAll, onBulkStatus, bulkBusy = false }: {
  recipes: Recipe[];
  onEdit: (recipe: Recipe) => void;
  onRemove: (recipe: Recipe) => void;
  onShowAll?: () => void;
  title: string;
  selectedIds?: Set<string>;
  onToggle?: (id: string) => void;
  onToggleAll?: (ids: string[]) => void;
  onBulkStatus?: (status: Recipe['status']) => void;
  bulkBusy?: boolean;
}) {
  const selectable = Boolean(selectedIds && onToggle && onToggleAll && onBulkStatus);
  const selectedCount = selectedIds?.size ?? 0;
  const allVisibleSelected = selectable && recipes.length > 0 && recipes.every((recipe) => selectedIds?.has(recipe.id));
  return (
    <section className="mt-9 overflow-hidden rounded-3xl bg-white p-5 sm:p-7">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div><p className="text-xs font-bold uppercase tracking-[0.13em] text-[#77756c]">Catálogo</p><h2 className="mt-1 text-2xl font-bold">{title}</h2></div>
        {selectable ? (
          <div className="flex flex-wrap items-center justify-end gap-2">
            <label className="flex items-center gap-2 rounded-xl border border-[#d7d4ca] px-3 py-2 text-sm font-bold"><input type="checkbox" checked={allVisibleSelected} onChange={() => onToggleAll?.(recipes.map((recipe) => recipe.id))} /> Seleccionar todas</label>
            <span className="min-w-24 text-center text-sm font-semibold text-[#6f6d65]">{selectedCount} seleccionadas</span>
            <button disabled={!selectedCount || bulkBusy} onClick={() => onBulkStatus?.('Publicada')} className="rounded-xl bg-[#52745b] px-4 py-2 text-sm font-bold text-white disabled:cursor-not-allowed disabled:opacity-40">Publicar</button>
            <button disabled={!selectedCount || bulkBusy} onClick={() => onBulkStatus?.('Borrador')} className="rounded-xl bg-[#f2eee2] px-4 py-2 text-sm font-bold text-[#62583f] disabled:cursor-not-allowed disabled:opacity-40">Pasar a borrador</button>
          </div>
        ) : onShowAll && <button onClick={onShowAll} className="text-sm font-bold underline underline-offset-4">Ver todas</button>}
      </div>
      <div className="mt-6 divide-y divide-[#ebe8de]">
        {recipes.map((recipe, index) => (
          <article key={recipe.id} className={`grid items-center gap-4 py-4 ${selectable ? 'grid-cols-[28px_54px_1fr_auto] sm:grid-cols-[28px_58px_1fr_110px_130px]' : 'grid-cols-[54px_1fr_auto] sm:grid-cols-[58px_1fr_110px_130px]'}`}>
            {selectable && <input type="checkbox" checked={selectedIds?.has(recipe.id) ?? false} onChange={() => onToggle?.(recipe.id)} aria-label={`Seleccionar ${recipe.name}`} className="h-5 w-5" />}
            <div className={`grid h-14 w-14 place-items-center overflow-hidden rounded-2xl text-xl text-white ${index % 3 === 0 ? 'bg-[#b77137]' : index % 3 === 1 ? 'bg-[#a33f35]' : 'bg-[#52745b]'}`}>{recipe.image ? <img src={recipe.image} alt="" className="h-full w-full object-cover" /> : index % 3 === 0 ? '◒' : index % 3 === 1 ? '≋' : '✿'}</div>
            <button onClick={() => onEdit(recipe)} className="min-w-0 text-left"><h3 className="truncate font-bold">{recipe.name}</h3><p className="mt-1 text-xs text-[#77756c]">{recipe.source === 'user' ? `Enviada por ${recipe.author || 'usuario'} · ` : ''}{recipe.category} · {recipe.time} min · {recipe.servings} porciones{recipe.gallery?.length ? ` · ${recipe.gallery.length} fotos` : ''}</p></button>
            <span className={`hidden w-fit rounded-full px-3 py-1 text-xs font-bold sm:block ${recipe.status === 'Publicada' ? 'bg-[#eaf2dc] text-[#46652f]' : 'bg-[#f2eee2] text-[#766a49]'}`}>{recipe.status}</span>
            <div className="flex justify-end gap-1"><button onClick={() => onEdit(recipe)} aria-label={`Editar ${recipe.name}`} className="grid h-9 w-9 place-items-center rounded-full hover:bg-[#f0eee7]">✎</button><button onClick={() => onRemove(recipe)} aria-label={`Eliminar ${recipe.name}`} className="grid h-9 w-9 place-items-center rounded-full text-[#a13e35] hover:bg-[#fff0ed]">×</button></div>
          </article>
        ))}
      </div>
    </section>
  );
}

function Field({ label, hint, children }: { label: string; hint?: string; children: React.ReactNode }) {
  return <label className="block"><span className="mb-2 block text-sm font-bold">{label}</span>{children}{hint && <small className="mt-2 block text-[#77756c]">{hint}</small>}</label>;
}

function EmptyPanel({ title, text }: { title: string; text: string }) {
  return <section className="mt-9 rounded-3xl bg-white p-12 text-center"><span className="text-4xl">⌕</span><h2 className="mt-4 text-xl font-bold">{title}</h2><p className="mt-2 text-sm text-[#77756c]">{text}</p></section>;
}
