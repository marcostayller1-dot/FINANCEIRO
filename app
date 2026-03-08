import React, { useState, useMemo, useEffect } from 'react';
import { initializeApp } from 'firebase/app';
import { 
  getFirestore, collection, doc, onSnapshot, setDoc, 
  deleteDoc, updateDoc, query 
} from 'firebase/firestore';
import { 
  getAuth, signInAnonymously, onAuthStateChanged, signInWithCustomToken 
} from 'firebase/auth';
import { 
  XAxis, YAxis, CartesianGrid, Tooltip, ResponsiveContainer, 
  BarChart, Bar, Cell, PieChart, Pie
} from 'recharts';
import { 
  Wallet, 
  TrendingUp, 
  TrendingDown, 
  CheckCircle2, 
  AlertCircle, 
  PlusCircle, 
  Trash2,
  Pencil,
  X,
  Check,
  User,
  Loader2,
  Download
} from 'lucide-react';

// Configuração Firebase (Injetada pelo ambiente)
const firebaseConfig = JSON.parse(__firebase_config);
const app = initializeApp(firebaseConfig);
const auth = getAuth(app);
const db = getFirestore(app);
const appId = typeof __app_id !== 'undefined' ? __app_id : 'finance-app-pro';

const App = () => {
  const [user, setUser] = useState(null);
  const [loading, setLoading] = useState(true);
  const [salary, setSalary] = useState(1100);
  const [expenses, setExpenses] = useState([]);
  const [isEditingSalary, setIsEditingSalary] = useState(false);
  const [tempSalary, setTempSalary] = useState(1100);
  const [showModal, setShowModal] = useState(false);
  const [newItem, setNewItem] = useState({ produto: '', mes: 'JANEIRO', valor: '', pago: false });

  const meses = [
    'JANEIRO', 'FEVEREIRO', 'MARÇO', 'ABRIL', 'MAIO', 'JUNHO', 
    'JULHO', 'AGOSTO', 'SETEMBRO', 'OUTUBRO', 'NOVEMBRO', 'DEZEMBRO'
  ];

  // 1. Autenticação
  useEffect(() => {
    const initAuth = async () => {
      try {
        if (typeof __initial_auth_token !== 'undefined' && __initial_auth_token) {
          await signInWithCustomToken(auth, __initial_auth_token);
        } else {
          await signInAnonymously(auth);
        }
      } catch (error) {
        console.error("Erro na autenticação:", error);
      }
    };
    initAuth();
    const unsubscribe = onAuthStateChanged(auth, (u) => {
      setUser(u);
      if (u) setLoading(false);
    });
    return () => unsubscribe();
  }, []);

  // 2. Sincronização de Dados (Firestore)
  useEffect(() => {
    if (!user) return;

    const salaryDocRef = doc(db, 'artifacts', appId, 'users', user.uid, 'settings', 'salary');
    const expensesColRef = collection(db, 'artifacts', appId, 'users', user.uid, 'expenses');

    const unsubSalary = onSnapshot(salaryDocRef, (docSnap) => {
      if (docSnap.exists()) {
        setSalary(docSnap.data().value);
        setTempSalary(docSnap.data().value);
      }
    }, (err) => console.error("Erro ao ler salário:", err));

    const unsubExpenses = onSnapshot(query(expensesColRef), (querySnapshot) => {
      const data = [];
      querySnapshot.forEach((doc) => {
        data.push({ id: doc.id, ...doc.data() });
      });
      setExpenses(data);
    }, (err) => console.error("Erro ao ler despesas:", err));

    return () => {
      unsubSalary();
      unsubExpenses();
    };
  }, [user]);

  // Função para Exportar CSV (Compatível com Excel)
  const exportToExcel = () => {
    const headers = ['Produto', 'Mes', 'Valor', 'Status'];
    const rows = expenses.map(e => [
      e.produto,
      e.mes,
      e.valor.toString().replace('.', ','),
      e.pago ? 'Pago' : 'Pendente'
    ]);

    const csvContent = [
      headers.join(';'),
      ...rows.map(r => r.join(';'))
    ].join('\n');

    const blob = new Blob(["\ufeff" + csvContent], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.setAttribute('href', url);
    link.setAttribute('download', `meu_financeiro_${new Date().toLocaleDateString()}.csv`);
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  };

  const handleAddExpense = async (e) => {
    e.preventDefault();
    if (!newItem.produto || !newItem.valor || !user) return;
    
    const docId = Date.now().toString();
    const expenseRef = doc(db, 'artifacts', appId, 'users', user.uid, 'expenses', docId);
    
    try {
      await setDoc(expenseRef, {
        produto: newItem.produto,
        mes: newItem.mes,
        valor: parseFloat(newItem.valor),
        pago: newItem.pago,
        createdAt: new Date().toISOString()
      });
      setNewItem({ produto: '', mes: 'JANEIRO', valor: '', pago: false });
      setShowModal(false);
    } catch (error) {
      console.error("Erro ao adicionar:", error);
    }
  };

  const removeExpense = async (id) => {
    if (!user) return;
    try {
      await deleteDoc(doc(db, 'artifacts', appId, 'users', user.uid, 'expenses', id));
    } catch (error) {
      console.error("Erro ao remover:", error);
    }
  };

  const togglePago = async (id, currentStatus) => {
    if (!user) return;
    try {
      const expenseRef = doc(db, 'artifacts', appId, 'users', user.uid, 'expenses', id);
      await updateDoc(expenseRef, { pago: !currentStatus });
    } catch (error) {
      console.error("Erro ao atualizar status:", error);
    }
  };

  const saveSalary = async () => {
    if (!user) return;
    try {
      const salaryDocRef = doc(db, 'artifacts', appId, 'users', user.uid, 'settings', 'salary');
      await setDoc(salaryDocRef, { value: parseFloat(tempSalary) || 0 });
      setIsEditingSalary(false);
    } catch (error) {
      console.error("Erro ao salvar salário:", error);
    }
  };

  const stats = useMemo(() => {
    const totalGasto = expenses.reduce((acc, curr) => acc + curr.valor, 0);
    const totalPago = expenses.filter(e => e.pago).reduce((acc, curr) => acc + curr.valor, 0);
    const aPagar = totalGasto - totalPago;
    return { 
      totalGasto: Number(totalGasto.toFixed(2)), 
      totalPago: Number(totalPago.toFixed(2)), 
      aPagar: Number(aPagar.toFixed(2)) 
    };
  }, [expenses]);

  const chartData = useMemo(() => {
    return meses.map(mes => {
      const valor = expenses
        .filter(e => e.mes === mes)
        .reduce((acc, curr) => acc + curr.valor, 0);
      return { 
        name: mes, 
        valor: Number(valor.toFixed(2))
      };
    }).filter(d => d.valor > 0);
  }, [expenses]);

  const formatMoeda = (val) => val.toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' });

  if (loading) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-slate-50">
        <div className="flex flex-col items-center gap-4">
          <Loader2 className="w-12 h-12 text-indigo-600 animate-spin" />
          <p className="text-slate-500 font-medium">Conectando à nuvem...</p>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-slate-50 p-4 md:p-8 font-sans text-slate-900">
      <header className="max-w-7xl mx-auto mb-8 flex flex-col md:flex-row md:items-center justify-between gap-4">
        <div>
          <h1 className="text-3xl font-bold tracking-tight text-slate-800">Financeiro Pro</h1>
          <p className="text-slate-500 flex items-center gap-2">
            <CheckCircle2 size={14} className="text-emerald-500" /> Sincronizado e Exportável
          </p>
        </div>
        
        <div className="flex flex-wrap items-center gap-4">
          <button 
            onClick={exportToExcel}
            className="flex items-center gap-2 px-4 py-3 bg-emerald-50 text-emerald-700 rounded-2xl border border-emerald-100 font-bold text-sm hover:bg-emerald-100 transition-all"
          >
            <Download size={18} /> Exportar Excel
          </button>

          <div className="flex items-center gap-3 bg-white p-3 rounded-2xl shadow-sm border border-slate-100 min-w-[220px]">
            <div className="p-2 bg-indigo-100 rounded-xl">
              <Wallet className="text-indigo-600 w-6 h-6" />
            </div>
            <div className="flex-1">
              <p className="text-[10px] text-slate-400 font-bold uppercase tracking-tighter">Salário Mensal</p>
              {isEditingSalary ? (
                <div className="flex items-center gap-2">
                  <input 
                    type="number" 
                    value={tempSalary} 
                    onChange={(e) => setTempSalary(e.target.value)}
                    className="w-24 border rounded px-1 text-sm font-bold focus:outline-indigo-500"
                    autoFocus
                  />
                  <button onClick={saveSalary} className="text-emerald-500 hover:scale-110"><Check size={18}/></button>
                </div>
              ) : (
                <div className="flex items-center justify-between group">
                  <p className="text-lg font-bold">{formatMoeda(salary)}</p>
                  <button 
                    onClick={() => setIsEditingSalary(true)}
                    className="text-slate-300 group-hover:text-indigo-500 transition-colors"
                  >
                    <Pencil size={14} />
                  </button>
                </div>
              )}
            </div>
          </div>
        </div>
      </header>

      <main className="max-w-7xl mx-auto space-y-6 pb-12">
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          <Card title="Total Gasto" value={stats.totalGasto} icon={<TrendingDown className="text-rose-500" />} color="border-rose-200" bg="bg-rose-50" />
          <Card title="Pago" value={stats.totalPago} icon={<CheckCircle2 className="text-emerald-500" />} color="border-emerald-200" bg="bg-emerald-50" />
          <Card title="Pendente" value={stats.aPagar} icon={<AlertCircle className="text-amber-500" />} color="border-amber-200" bg="bg-amber-50" />
          <Card title="Disponível" value={salary - stats.aPagar} icon={<TrendingUp className="text-indigo-500" />} color="border-indigo-200" bg="bg-indigo-50" />
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <div className="lg:col-span-2 bg-white p-6 rounded-3xl shadow-sm border border-slate-100">
            <h2 className="text-xl font-bold mb-6">Gastos por Mês</h2>
            <div className="h-72">
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={chartData}>
                  <CartesianGrid strokeDasharray="3 3" vertical={false} stroke="#f1f5f9" />
                  <XAxis dataKey="name" axisLine={false} tickLine={false} tick={{fill: '#94a3b8', fontSize: 10}} dy={10} />
                  <YAxis axisLine={false} tickLine={false} tick={{fill: '#94a3b8', fontSize: 12}} />
                  <Tooltip 
                    cursor={{fill: '#f8fafc'}}
                    formatter={(value) => formatMoeda(value)}
                    contentStyle={{borderRadius: '16px', border: 'none', boxShadow: '0 10px 15px -3px rgba(0,0,0,0.1)'}}
                  />
                  <Bar dataKey="valor" fill="#6366f1" radius={[6, 6, 0, 0]} barSize={40} />
                </BarChart>
              </ResponsiveContainer>
            </div>
          </div>

          <div className="bg-white p-6 rounded-3xl shadow-sm border border-slate-100 flex flex-col justify-center items-center">
            <h2 className="text-xl font-bold mb-2">Saúde Financeira</h2>
            <div className="relative w-full h-48">
               <ResponsiveContainer width="100%" height="100%">
                  <PieChart>
                    <Pie
                      data={[
                        { name: 'Pago', value: stats.totalPago || 0.0001 },
                        { name: 'Pendente', value: stats.aPagar || 0.0001 }
                      ]}
                      innerRadius={60}
                      outerRadius={80}
                      paddingAngle={5}
                      dataKey="value"
                    >
                      <Cell fill="#10b981" />
                      <Cell fill="#f59e0b" />
                    </Pie>
                  </PieChart>
               </ResponsiveContainer>
               <div className="absolute inset-0 flex flex-col items-center justify-center pointer-events-none">
                  <span className="text-2xl font-bold">
                    {stats.totalGasto > 0 ? Math.round((stats.totalPago/stats.totalGasto)*100) : 0}%
                  </span>
                  <span className="text-[10px] text-slate-400 uppercase font-bold tracking-wider">Concluído</span>
               </div>
            </div>
          </div>
        </div>

        <div className="bg-white rounded-3xl shadow-sm border border-slate-100 overflow-hidden">
          <div className="p-6 border-b border-slate-50 flex items-center justify-between">
            <h2 className="text-xl font-bold">Histórico</h2>
            <button 
              onClick={() => setShowModal(true)}
              className="flex items-center gap-2 text-sm bg-indigo-600 text-white px-4 py-2 rounded-xl hover:bg-indigo-700 transition-all shadow-sm"
            >
              <PlusCircle size={18} /> Adicionar
            </button>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-left">
              <thead>
                <tr className="bg-slate-50/50 text-slate-400 text-[10px] font-bold uppercase tracking-widest">
                  <th className="px-6 py-4">Produto</th>
                  <th className="px-6 py-4">Mês</th>
                  <th className="px-6 py-4">Valor</th>
                  <th className="px-6 py-4">Status</th>
                  <th className="px-6 py-4 text-right">Ações</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-50">
                {expenses.length === 0 ? (
                  <tr>
                    <td colSpan="5" className="px-6 py-12 text-center text-slate-400 font-medium">
                      Comece adicionando uma conta ou compra.
                    </td>
                  </tr>
                ) : (
                  expenses.map((item) => (
                    <tr key={item.id} className="hover:bg-slate-50/30 transition-colors group">
                      <td className="px-6 py-4 font-medium text-slate-700">{item.produto}</td>
                      <td className="px-6 py-4 italic text-slate-500 text-sm">{item.mes}</td>
                      <td className="px-6 py-4 font-bold text-slate-900">{formatMoeda(item.valor)}</td>
                      <td className="px-6 py-4">
                        <button 
                          onClick={() => togglePago(item.id, item.pago)}
                          className={`inline-flex items-center gap-1 px-3 py-1 rounded-full text-[10px] font-bold uppercase transition-all ${
                            item.pago ? 'text-emerald-600 bg-emerald-50' : 'text-amber-600 bg-amber-50'
                          }`}
                        >
                          {item.pago ? 'Pago' : 'Pendente'}
                        </button>
                      </td>
                      <td className="px-6 py-4 text-right">
                        <button 
                          onClick={() => removeExpense(item.id)}
                          className="p-2 text-slate-300 hover:text-rose-500 hover:bg-rose-50 rounded-lg transition-all"
                        >
                          <Trash2 size={16} />
                        </button>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        <footer className="flex items-center justify-between text-[10px] text-slate-400 font-mono bg-white p-4 rounded-2xl border border-slate-100">
           <div className="flex items-center gap-2">
             <User size={12}/>
             <span>ID: {user?.uid}</span>
           </div>
           <span>BANCO DE DADOS ATIVO</span>
        </footer>
      </main>

      {showModal && (
        <div className="fixed inset-0 bg-slate-900/40 backdrop-blur-sm z-50 flex items-center justify-center p-4">
          <div className="bg-white rounded-3xl shadow-xl max-w-md w-full p-6 animate-in fade-in zoom-in duration-200">
            <div className="flex justify-between items-center mb-6">
              <h3 className="text-xl font-bold">Novo Gasto</h3>
              <button onClick={() => setShowModal(false)} className="text-slate-400 hover:text-slate-600"><X size={20}/></button>
            </div>
            <form onSubmit={handleAddExpense} className="space-y-4">
              <input 
                type="text" 
                required
                placeholder="Nome do Produto"
                className="w-full border border-slate-200 rounded-xl px-4 py-2 focus:ring-2 focus:ring-indigo-500 outline-none"
                value={newItem.produto}
                onChange={(e) => setNewItem({...newItem, produto: e.target.value})}
              />
              <div className="grid grid-cols-2 gap-4">
                <select 
                  className="w-full border border-slate-200 rounded-xl px-4 py-2 outline-none"
                  value={newItem.mes}
                  onChange={(e) => setNewItem({...newItem, mes: e.target.value})}
                >
                  {meses.map(m => <option key={m} value={m}>{m}</option>)}
                </select>
                <input 
                  type="number" 
                  step="0.01"
                  required
                  placeholder="Valor"
                  className="w-full border border-slate-200 rounded-xl px-4 py-2 outline-none"
                  value={newItem.valor}
                  onChange={(e) => setNewItem({...newItem, valor: e.target.value})}
                />
              </div>
              <button type="submit" className="w-full bg-indigo-600 text-white font-bold py-3 rounded-xl hover:bg-indigo-700 transition-all mt-4">
                Salvar na Nuvem
              </button>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};

const Card = ({ title, value, icon, color, bg }) => (
  <div className={`bg-white p-5 rounded-3xl shadow-sm border-l-4 ${color} hover:shadow-md transition-all`}>
    <div className="flex justify-between items-start mb-4">
      <div className={`p-2 rounded-xl ${bg}`}>{icon}</div>
    </div>
    <p className="text-slate-400 text-[10px] font-bold uppercase tracking-wider mb-1">{title}</p>
    <p className="text-xl font-black text-slate-800">
      {value.toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' })}
    </p>
  </div>
);

export default App;
