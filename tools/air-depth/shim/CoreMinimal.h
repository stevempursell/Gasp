// A small stand-in for the parts of Unreal's CoreMinimal.h that the files in Source/Gasp/Private/Sim use, so
// tools/air-depth can compile those files unchanged without Unreal (backlog F20). It holds containers, maths helpers
// and names only: no game rule and no tuning number lives here. The game never includes this file.

#pragma once

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <limits>
#include <optional>
#include <string>
#include <utility>
#include <vector>

using int32 = std::int32_t;
using int64 = std::int64_t;
using uint8 = std::uint8_t;
using TCHAR = wchar_t;

#define TEXT(X) L##X
#define GASP_API
#define check(X) do { if (!(X)) { std::fprintf(stderr, "check failed: %s (%s:%d)\n", #X, __FILE__, __LINE__); std::abort(); } } while (0)
#define UE_ARRAY_COUNT(A) (int32)(sizeof(A) / sizeof((A)[0]))

inline constexpr int32 INDEX_NONE = -1;
inline constexpr double UE_DOUBLE_PI = 3.141592653589793238462643383279502884197;
inline constexpr double UE_DOUBLE_SMALL_NUMBER = 1.0e-8;
inline constexpr double UE_DOUBLE_KINDA_SMALL_NUMBER = 1.0e-4;
inline constexpr double UE_DOUBLE_BIG_NUMBER = 3.4e+38;

template <typename T> struct TNumericLimits { static constexpr T Max() { return std::numeric_limits<T>::max(); } };

struct FMath
{
	static double Abs(double X) { return std::fabs(X); }
	template <typename T> static T Max(T A, T B) { return A > B ? A : B; }
	template <typename T> static T Min(T A, T B) { return A < B ? A : B; }
	template <typename T> static T Min3(T A, T B, T C) { return Min(Min(A, B), C); }
	template <typename T> static T Clamp(T X, T Lo, T Hi) { return X < Lo ? Lo : (X < Hi ? X : Hi); }
	static double Lerp(double A, double B, double Alpha) { return A + Alpha * (B - A); }
	static double Exp(double X) { return std::exp(X); }
	static double Loge(double X) { return std::log(X); }
	static double Pow(double X, double Y) { return std::pow(X, Y); }
	static double Sqrt(double X) { return std::sqrt(X); }
	static double Sin(double X) { return std::sin(X); }
	static double Cos(double X) { return std::cos(X); }
	static double Fmod(double X, double Y) { return std::fmod(X, Y); }
	static int32 FloorToInt32(double X) { return (int32)std::floor(X); }
	static bool IsNearlyEqual(double A, double B, double Tolerance = UE_DOUBLE_SMALL_NUMBER) { return std::fabs(A - B) <= Tolerance; }
	static double DegreesToRadians(double X) { return X * UE_DOUBLE_PI / 180.0; }
	static double UnwindDegrees(double A) { while (A > 180.0) { A -= 360.0; } while (A < -180.0) { A += 360.0; } return A; }
};

struct FVector
{
	double X = 0.0, Y = 0.0, Z = 0.0;
	FVector() = default;
	FVector(double InX, double InY, double InZ) : X(InX), Y(InY), Z(InZ) {}
	FVector operator+(const FVector& V) const { return { X + V.X, Y + V.Y, Z + V.Z }; }
	FVector operator-(const FVector& V) const { return { X - V.X, Y - V.Y, Z - V.Z }; }
	FVector operator*(double S) const { return { X * S, Y * S, Z * S }; }
	FVector operator/(double S) const { return { X / S, Y / S, Z / S }; }
	FVector& operator+=(const FVector& V) { X += V.X; Y += V.Y; Z += V.Z; return *this; }
	bool IsZero() const { return X == 0.0 && Y == 0.0 && Z == 0.0; }
	static const FVector ZeroVector;
};
inline const FVector FVector::ZeroVector{};

struct FName
{
	std::wstring Text;
	FName() = default;
	explicit FName(const TCHAR* In) : Text(In) {}
	bool operator==(const FName& Other) const { return Text == Other.Text; }
};

template <typename T> struct TOptional
{
	std::optional<T> Held;
	TOptional() = default;
	TOptional(const T& In) : Held(In) {}
	bool IsSet() const { return Held.has_value(); }
	const T& GetValue() const { return *Held; }
	void Reset() { Held.reset(); }
	TOptional& operator=(const T& In) { Held = In; return *this; }
};

template <int32 N> struct TInlineAllocator {};
struct FShimDefaultAllocator {};

template <typename T, typename Allocator = FShimDefaultAllocator> struct TArray
{
	std::vector<T> Items;
	TArray() = default;
	TArray(std::initializer_list<T> In) : Items(In) {}
	TArray(const T* Data, int32 Count) : Items(Data, Data + Count) {}
	int32 Num() const { return (int32)Items.size(); }
	bool IsEmpty() const { return Items.empty(); }
	const T* GetData() const { return Items.data(); }
	int32 Add(const T& In) { Items.push_back(In); return Num() - 1; }
	T& AddDefaulted_GetRef() { Items.emplace_back(); return Items.back(); }
	int32 AddUnique(const T& In)
	{
		for (int32 I = 0; I < Num(); ++I) { if (Items[I] == In) { return I; } }
		return Add(In);
	}
	void SetNumZeroed(int32 Count) { Items.assign(Count, T{}); }
	void Reset() { Items.clear(); }
	void Sort() { std::sort(Items.begin(), Items.end()); }
	void RemoveAt(int32 Index) { Items.erase(Items.begin() + Index); }
	int32 Remove(const T& In) { return RemoveAll([&In](const T& Each) { return Each == In; }); }
	template <typename P> int32 RemoveAll(P Pred)
	{
		const size_t Before = Items.size();
		Items.erase(std::remove_if(Items.begin(), Items.end(), Pred), Items.end());
		return (int32)(Before - Items.size());
	}
	template <typename P> T* FindByPredicate(P Pred) { for (T& E : Items) { if (Pred(E)) { return &E; } } return nullptr; }
	template <typename P> const T* FindByPredicate(P Pred) const { for (const T& E : Items) { if (Pred(E)) { return &E; } } return nullptr; }
	template <typename P> int32 IndexOfByPredicate(P Pred) const { for (int32 I = 0; I < Num(); ++I) { if (Pred(Items[I])) { return I; } } return INDEX_NONE; }
	T& operator[](int32 I) { return Items[I]; }
	const T& operator[](int32 I) const { return Items[I]; }
	auto begin() { return Items.begin(); }
	auto end() { return Items.end(); }
	auto begin() const { return Items.begin(); }
	auto end() const { return Items.end(); }
};

template <typename T> struct TConstArrayView
{
	const T* Data = nullptr;
	int32 Count = 0;
	TConstArrayView() = default;
	TConstArrayView(std::initializer_list<T> In) : Data(In.begin()), Count((int32)In.size()) {}
	TConstArrayView(const TArray<T>& In) : Data(In.GetData()), Count(In.Num()) {}
	const T* GetData() const { return Data; }
	int32 Num() const { return Count; }
};

template <typename K, typename V> struct TPair { K Key; V Value; };

// Insertion-ordered, searched in a line: the rigs here hold a handful of pieces.
template <typename K, typename V> struct TMap
{
	std::vector<TPair<K, V>> Items;
	V* Find(const K& Key) { for (auto& P : Items) { if (P.Key == Key) { return &P.Value; } } return nullptr; }
	const V* Find(const K& Key) const { for (const auto& P : Items) { if (P.Key == Key) { return &P.Value; } } return nullptr; }
	bool Contains(const K& Key) const { return Find(Key) != nullptr; }
	V& Add(const K& Key, const V& Value)
	{
		if (V* Found = Find(Key)) { *Found = Value; return *Found; }
		Items.push_back({ Key, Value });
		return Items.back().Value;
	}
	V& FindOrAdd(const K& Key) { if (V* Found = Find(Key)) { return *Found; } return Add(Key, V{}); }
	V& operator[](const K& Key) { V* Found = Find(Key); check(Found); return *Found; }
	const V& operator[](const K& Key) const { const V* Found = Find(Key); check(Found); return *Found; }
	int32 Remove(const K& Key)
	{
		for (size_t I = 0; I < Items.size(); ++I) { if (Items[I].Key == Key) { Items.erase(Items.begin() + I); return 1; } }
		return 0;
	}
	V FindAndRemoveChecked(const K& Key) { V* Found = Find(Key); check(Found); V Copy = *Found; Remove(Key); return Copy; }
	template <typename A> void GetKeys(TArray<K, A>& Out) const { Out.Reset(); for (const auto& P : Items) { Out.Add(P.Key); } }
	auto begin() { return Items.begin(); }
	auto end() { return Items.end(); }
	auto begin() const { return Items.begin(); }
	auto end() const { return Items.end(); }
};

template <typename K, typename V> struct TMultiMap
{
	std::vector<TPair<K, V>> Items;
	void Add(const K& Key, const V& Value) { Items.push_back({ Key, Value }); }
	void MultiFind(const K& Key, TArray<V>& Out, bool = false) const { for (const auto& P : Items) { if (P.Key == Key) { Out.Add(P.Value); } } }
};
